// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform
import time

// Completes code-cache files. A visit stores only the functions it compiled,
// so a later visit that calls another one parses the whole source again. A
// page that stored an incomplete file leaves a job beside the cache and asks
// its host to start a helper process, which compiles every remaining function
// without running any of the source. None of that work or memory is the
// page's, and a helper that fails costs only a later parse.
//
// Class field initializers whose code embeds the field's name stay out.

// Larger sources are stored but not completed.
const code_cache_completion_source_limit = 8 << 20
// A job whose helper died leaves its marker; it is not retried before this.
const code_cache_job_retry_seconds = 24 * 3600
const code_cache_completion_disabled = os.getenv('VOX_LIBJS_CODE_CACHE_COMPLETE') == '0'
const code_cache_fresh_job_vm = os.getenv('VOX_LIBJS_CODE_CACHE_FRESH_JOB_VM') == '1'
const code_cache_job_source_reference = os.getenv('VOX_LIBJS_CODE_CACHE_JOB_SOURCE_REFERENCE') != '0'
// Empty jobs encode this depth implicitly. Keep the on-disk value fixed
// even if the browser changes its parser options.
const empty_job_depth = u32(256)
const empty_cache_jobs = os.getenv('VOX_LIBJS_EMPTY_CACHE_JOBS') != '0'
const trace_cache_jobs = os.getenv('VOX_LIBJS_TRACE_CACHE_JOBS') == '1'
const share_native_template_bytecode = os.getenv('VOX_LIBJS_NATIVE_TEMPLATE_BYTECODE') != '0'
const retain_native_template_syntax = os.getenv('VOX_LIBJS_CODE_CACHE_RETAIN_TEMPLATE_SYNTAX') != '0'
const prioritize_native_template_syntax = os.getenv('VOX_LIBJS_CODE_CACHE_PRIORITIZE_TEMPLATE_SYNTAX') != '0'
const native_template_syntax_limit = i64(64 << 20)
const native_template_syntax_grace_ns = i64(3 * time.second)

struct NativeTemplateBytecodeJob {
	parsed &ParsedSource
mut:
	syntax_capacity i64
	syntax_held_until_ns i64
}

struct NativeTemplateSyntaxReservation {
	key          voidptr
	source_bytes int
	capacity     i64
}

fn code_cache_jobs_directory(directory string) string {
	return os.join_path(directory, 'jobs')
}

pub fn code_cache_completion_has_jobs(directory string) bool {
	entries := os.ls(code_cache_jobs_directory(directory)) or { return false }
	return entries.any(it.ends_with('.job') && platform.is_cache_file_name(it, 64))
}

// Leaves jobs for the incomplete files this VM wrote or loaded.
fn (mut vm VM) request_code_cache_completion() {
	if vm.code_cache_incomplete.len == 0 || vm.host_wants_code_cache_completion == unsafe { nil }
		|| code_cache_completion_disabled {
		return
	}
	mut pending := false
	mut deferred := 0
	{
		mut scratch := platform.begin_thread_scratch('LibJS code cache jobs')
		defer { scratch.finish() }
		for source in vm.code_cache_incomplete {
			if source.complete_written { continue }
			if vm.native_templates_own_bytecode(source.parsed) {
				vm.code_cache_incomplete[deferred] = source
				deferred++
			} else if vm.queue_code_cache_job(source) {
				pending = true
			}
		}
	}
	vm.code_cache_incomplete.trim(deferred)
	if pending { vm.host_wants_code_cache_completion() }
}

// Native templates already compile the same uncalled module bodies into
// bytecode. Let the document use that work for its incomplete cache file.
pub fn (mut vm VM) reserve_native_template_bytecode(parsed &ParsedSource) {
	if !share_native_template_bytecode || code_cache_completion_disabled || !vm.code_cache_enabled()
		|| vm.host_wants_code_cache_completion == unsafe { nil }
		|| parsed.source_text.len > code_cache_completion_source_limit {
		return
	}
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if !cache.collect_cold_executables && cache.stats.cache_misses == 0 { return }
	key := voidptr(parsed)
	if key in cache.module_bytecode_jobs { return }
	mut job := NativeTemplateBytecodeJob{parsed: parsed}
	if retain_native_template_syntax && parsed.syntax_attached {
		mut capacity := parsed.syntax_scope.capacity()
		if capacity == 0 {
			// GC builds have no detached arena to measure. Charge by input
			// size with a floor so many tiny sources cannot fill the queue.
			capacity = i64(parsed.source_text.len) * 32 + (256 << 10)
		}
		needed := capacity - (native_template_syntax_limit - cache.template_syntax_reserved)
		if needed <= 0 || (prioritize_native_template_syntax && capacity <= native_template_syntax_limit
			&& cache.reclaim_template_syntax_capacity(parsed.source_text.len, needed)) {
			job.syntax_capacity = capacity
			cache.template_syntax_reserved += capacity
		}
		if report_syntax_release {
			eprintln('LibJS template syntax: ${parsed.source_text.len} source bytes, ${job.syntax_capacity}/${capacity} arena bytes reserved, ${cache.template_syntax_reserved} total')
		}
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cache.module_bytecode_jobs[key] = job
}

// Before their idle deadlines, reservations can move to a source whose
// reparse would span more input. Already-held syntax keeps its deadline.
fn (mut cache NativeCodeCache) reclaim_template_syntax_capacity(source_bytes int, needed i64) bool {
	mut scratch := platform.begin_thread_scratch('LibJS template syntax reservations')
	defer { scratch.finish() }
	mut available := []NativeTemplateSyntaxReservation{}
	mut available_bytes := i64(0)
	for key, job in cache.module_bytecode_jobs {
		length := job.parsed.source_text.len
		if job.syntax_capacity == 0 || job.syntax_held_until_ns != 0 || length >= source_bytes {
			continue
		}
		available << NativeTemplateSyntaxReservation{key, length, job.syntax_capacity}
		available_bytes += job.syntax_capacity
	}
	if available_bytes < needed { return false }
	// Evict the least source text per arena byte first. A small source in
	// a small arena can cost more to reparse per byte freed than a larger
	// source whose syntax took disproportionately more space.
	available.sort_with_compare(fn (a &NativeTemplateSyntaxReservation, b &NativeTemplateSyntaxReservation) int {
		left := i64(a.source_bytes) * b.capacity
		right := i64(b.source_bytes) * a.capacity
		return if left < right { -1 } else if left > right { 1 } else { 0 }
	})
	mut reclaimed := i64(0)
	mut displaced_source_bytes := 0
	mut number := 0
	for reservation in available {
		displaced_source_bytes += reservation.source_bytes
		if displaced_source_bytes >= source_bytes { return false }
		reclaimed += reservation.capacity
		number++
		if reclaimed >= needed { break }
	}
	// An update to an existing map entry can grow the map. Its backing
	// storage outlives the scratch list of reservations.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	for index in 0 .. number {
		reservation := available[index]
		mut job := cache.module_bytecode_jobs[reservation.key] or {
			panic('A selected template syntax reservation vanished')
		}
		job.syntax_capacity = 0
		cache.module_bytecode_jobs[reservation.key] = job
	}
	cache.template_syntax_reserved -= reclaimed
	return true
}

fn (vm &VM) native_templates_own_bytecode(parsed &ParsedSource) bool {
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	return voidptr(parsed) in cache.module_bytecode_jobs
}

fn (job &NativeTemplateBytecodeJob) syntax_grace_deadline(idle_deadline i64) i64 {
	if job.syntax_capacity == 0 { return idle_deadline }
	if job.syntax_held_until_ns == 0 { return idle_deadline + native_template_syntax_grace_ns }
	return if idle_deadline > job.syntax_held_until_ns { idle_deadline } else { job.syntax_held_until_ns }
}

fn (vm &VM) native_template_syntax_deadline(parsed &ParsedSource, idle_deadline i64) i64 {
	if !retain_native_template_syntax { return idle_deadline }
	tier := vm.native_tier or { return idle_deadline }
	cache := tier.persistent or { return idle_deadline }
	job := cache.module_bytecode_jobs[voidptr(parsed)] or { return idle_deadline }
	// Visit the original deadline once so cancellation can distinguish syntax
	// whose first cache write was deferred from syntax that was still in use.
	if job.syntax_held_until_ns == 0 { return idle_deadline }
	return job.syntax_grace_deadline(idle_deadline)
}

// The host uses the existing grace period to select its next bounded
// template batch. A queued reservation has no deadline until idle cleanup
// actually defers releasing its source.
pub fn (vm &VM) native_template_syntax_is_held(parsed &ParsedSource, now_ns i64) bool {
	if !parsed.syntax_attached { return false }
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	job := cache.module_bytecode_jobs[voidptr(parsed)] or { return false }
	return job.syntax_capacity > 0 && now_ns < job.syntax_held_until_ns
}

fn (mut vm VM) defer_native_template_syntax_release(parsed &ParsedSource, idle_deadline i64, now_ns i64) bool {
	if !retain_native_template_syntax { return false }
	mut tier := vm.native_tier or { return false }
	mut cache := tier.persistent or { return false }
	key := voidptr(parsed)
	mut job := cache.module_bytecode_jobs[key] or { return false }
	if job.syntax_capacity == 0 { return false }
	deadline := job.syntax_grace_deadline(idle_deadline)
	keep := now_ns < deadline
	if !keep {
		if report_syntax_release {
			eprintln('LibJS template syntax expired: ${parsed.source_text.len} source bytes')
		}
		cache.template_syntax_reserved -= job.syntax_capacity
		job.syntax_capacity = 0
	} else if job.syntax_held_until_ns == 0 {
		job.syntax_held_until_ns = deadline
	} else {
		return true
	}
	persistent := platform.enter_persistent()
	cache.module_bytecode_jobs[key] = job
	platform.leave_persistent(persistent)
	return keep
}

pub fn (mut vm VM) finish_native_template_bytecode(parsed &ParsedSource) {
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	job := cache.module_bytecode_jobs[voidptr(parsed)] or { return }
	cache.template_syntax_reserved -= job.syntax_capacity
	cache.module_bytecode_jobs.delete(voidptr(parsed))
	if source := code_cache_entry(parsed) {
		if (job.syntax_held_until_ns != 0 || vm.code_cache_incomplete.any(voidptr(it) == voidptr(source)))
			&& source.is_dirty() {
			// Write the completed templates before the helper sees a partial
			// file or a source whose first cache write was deferred.
			parsed.release_syntax()
			vm.write_code_cache(parsed)
			if report_syntax_release && source.complete_written {
				eprintln('LibJS code cache: native templates completed ${parsed.source_text.len} B source')
			}
		}
	}
	vm.request_code_cache_completion()
}

// Closing a document or giving up on native compilation hands unfinished
// files back to the same helper used by documents without native templates.
pub fn (mut vm VM) cancel_native_template_bytecode() {
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if cache.module_bytecode_jobs.len == 0 { return }
	if vm.native_code_cache_is_idle() {
		for _, job in cache.module_bytecode_jobs {
			if job.syntax_held_until_ns != 0 && job.parsed.syntax_attached {
				job.parsed.release_syntax()
				vm.write_code_cache(job.parsed)
			}
		}
	}
	cache.module_bytecode_jobs.clear()
	cache.template_syntax_reserved = 0
	vm.request_code_cache_completion()
}

// An existing unclaimed job also needs a wakeup after an interrupted helper.
fn (vm &VM) queue_code_cache_job(source &CodeCacheSource) bool {
	parsed := source.parsed
	if parsed.source_text.len > code_cache_completion_source_limit { return false }
	jobs := code_cache_jobs_directory(vm.code_cache_directory)
	path := os.join_path(jobs, source.key + '.job')
	if os.exists(os.join_path(jobs, source.key + '.run')) { return false }
	if empty_cache_jobs && code_cache_job_source_reference && parsed.syntax_recursion_depth == empty_job_depth {
		// Creation publishes the entire job. Never truncate a competing job.
		mut file := os.open_file(path, 'wx', 0o600) or {
			if os.exists(path) { return true }
			os.mkdir_all(jobs) or { return false }
			os.open_file(path, 'wx', 0o600) or { return os.exists(path) }
		}
		file.close()
		if trace_cache_jobs { eprintln('VOX_CACHE_JOB empty ${parsed.syntax_type}') }
		return true
	}
	if os.exists(path) { return true }
	os.mkdir_all(jobs) or { return false }
	temporary := path + '.${os.getpid()}.tmp'
	kind := if parsed.syntax_type == .module { 'module' } else { 'script' }
	// The partial cache already contains the source text. An empty job
	// payload tells the worker to validate and borrow it from that file.
	header := '${kind}\n${parsed.syntax_recursion_depth}\n'
	payload := if code_cache_job_source_reference { header } else { header + parsed.source_text }
	os.write_file(temporary, payload) or { return false }
	os.rename(temporary, path) or {
		os.rm(temporary) or {}
		return false
	}
	if trace_cache_jobs { eprintln('VOX_CACHE_JOB header ${kind}') }
	return true
}

pub struct CodeCacheCompletionBatch {
	directory string
	jobs      string
mut:
	entries   []string
	next_entry int
	vm ?&VM
}

// Take a snapshot of jobs already published by the browser.
pub fn new_code_cache_completion_batch(directory string) CodeCacheCompletionBatch {
	jobs := code_cache_jobs_directory(directory)
	return CodeCacheCompletionBatch{directory: directory, jobs: jobs, entries: os.ls(jobs) or { []string{} }}
}

// An idle helper can pick up newly published jobs within its current batch.
// It keeps the compiler VM but replaces the exhausted directory listing.
pub fn (mut batch CodeCacheCompletionBatch) refresh_jobs() {
	batch.entries = os.ls(batch.jobs) or { []string{} }
	batch.next_entry = 0
}

pub fn complete_next_code_cache_job(directory string) !bool {
	mut batch := new_code_cache_completion_batch(directory)
	return batch.complete_next()
}

// Takes one job and completes its file; false when the listing is exhausted.
// The marker stays if this process dies so that later visits can skip the job.
pub fn (mut batch CodeCacheCompletionBatch) complete_next() !bool {
	now := time.now().unix()
	for batch.next_entry < batch.entries.len {
		name := batch.entries[batch.next_entry]
		batch.next_entry++
		if !platform.is_cache_file_name(name, 64) { continue }
		path := os.join_path(batch.jobs, name)
		if !name.ends_with('.job') {
			if now - os.file_last_mod_unix(path) > code_cache_job_retry_seconds { os.rm(path) or {} }
			continue
		}
		key := name.all_before('.')
		marker := os.join_path(batch.jobs, key + '.run')
		os.rename(path, marker) or {
			if os.exists(path) { return err }
			continue
		}
		// The age of a marker counts from here.
		os.utime(marker, int(now), int(now)) or {}
		batch.complete_job(key, marker) or {
			if report_syntax_release { eprintln('LibJS code cache: not completed: ${err.msg()}') }
		}
		os.rm(marker) or {}
		return true
	}
	return false
}

fn decode_completion_job(text string) !(?SourceType, u32, ?string) {
	// The cache header supplies the kind. The worker checks it and the
	// implicit depth against the key derived from the mapped source.
	if text.len == 0 { return none, empty_job_depth, none }
	kind_end := text.index('\n') or { return error('job') }
	depth_end := text.index_after('\n', kind_end + 1) or { return error('job') }
	kind := if text[..kind_end] == 'module' { SourceType.module } else { SourceType.script }
	depth := u32(text[kind_end + 1..depth_end].int())
	source := if depth_end + 1 == text.len { none } else { ?string(text[depth_end + 1..]) }
	return kind, depth, source
}

fn (mut batch CodeCacheCompletionBatch) complete_job(key string, path string) ! {
	kind, depth, source := decode_completion_job(os.read_file(path)!)!
	// Each job still compiles in a new realm. The helper runs no author code,
	// so the compiler's VM and immutable built-ins can serve the whole batch.
	mut vm := batch.vm or {
		mut worker := VM.create()
		worker.enable_code_cache(batch.directory)!
		if !code_cache_fresh_job_vm { batch.vm = worker }
		worker
	}
	parsed := vm.load_code_cache_for_key(source, kind, ParseOptions{max_recursion_depth: depth}, key) or {
		return error('no matching cache file for this completion job')
	}
	vm.complete_code_cache(parsed)!
}

// Compiles what the file of `parsed` lacks and writes it.
fn (mut vm VM) complete_code_cache(parsed &ParsedSource) ! {
	mut entry := code_cache_entry(parsed) or { return error('unregistered source') }
	if entry.complete { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut realm := Realm.create()
	global := Object.create(realm, none)
	realm.global_object = global
	realm.set_global_environment(GlobalEnvironment.create(global, global))
	mut context := ExecutionContext.create(0, [], 0)
	context.realm = realm
	context.lexical_environment = Environment(realm.global_environment_record())
	context.variable_environment = context.lexical_environment
	context.script_or_module = if parsed.syntax_type == .module {
		ScriptOrModule.from_module(Module(&SourceTextModule{module_realm: realm, parsed: parsed}))
	} else {
		ScriptOrModule.from_script(&Script{realm: realm, parsed: parsed})
	}
	vm.push_execution_context_checked(mut context)!
	defer { vm.pop_current_context() }
	owner, _ := vm.cached_top_level(parsed, '', 1) or { return error('no top level') }
	parsed.ensure_syntax()!
	for index in 0 .. parsed.function_table.entries.len {
		data := parsed.function_table.entries[index] or { continue }
		if entry.has_function(index) { continue }
		compile_code_cache_function(mut vm, realm, owner, data)
	}
	// Compiling a class registers its initializers, whose classes register
	// more: the list grows here.
	for index := 0; index < parsed.synthesized_records.len; index++ {
		data := parsed.synthesized_records[index]
		if index in entry.synthesized_offsets || index in entry.synthesized_pending
			|| initializer_embeds_field_name(parsed, data) {
			continue
		}
		compile_code_cache_function(mut vm, realm, owner, data)
	}
	parsed.release_syntax()
	entry.complete = true
	vm.write_code_cache(parsed)
	if entry.failed { return error('not written') }
}

// A function that does not compile keeps failing, or parsing, where it is called.
fn compile_code_cache_function(mut vm VM, realm &Realm, owner &Executable, data &JsFunctionData) {
	validate_function_source_range(owner, data) or { return }
	// No author code runs: compiling needs no function object or environment.
	mut function := ECMAScriptFunction{
		object: unsafe { nil }
		realm_: realm
		data: data
		source: owner
	}
	function.compile(mut vm) or {
		if report_syntax_release { eprintln('LibJS code cache: not compiled at ${data.source_text_start}: ${err.msg()}') }
	}
}

fn initializer_embeds_field_name(parsed &ParsedSource, data &JsFunctionData) bool {
	if data.body.kind.tag != .class_field_initializer { return false }
	expression := data.body.kind.expression() or { return true }
	return expression.kind.tag == .function_expr && parsed.function_table.get(expression.kind.function_id).name == none
}
