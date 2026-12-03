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
const share_native_template_bytecode = os.getenv('VOX_LIBJS_NATIVE_TEMPLATE_BYTECODE') != '0'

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
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cache.module_bytecode_jobs[voidptr(parsed)] = true
}

fn (vm &VM) native_templates_own_bytecode(parsed &ParsedSource) bool {
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	return voidptr(parsed) in cache.module_bytecode_jobs
}

pub fn (mut vm VM) finish_native_template_bytecode(parsed &ParsedSource) {
	mut tier := vm.native_tier or { return }
	mut cache := tier.persistent or { return }
	if voidptr(parsed) !in cache.module_bytecode_jobs { return }
	cache.module_bytecode_jobs.delete(voidptr(parsed))
	if source := code_cache_entry(parsed) {
		if vm.code_cache_incomplete.any(voidptr(it) == voidptr(source)) && source.is_dirty() {
			// This source had already released its syntax once. Publish the
			// new bytecode before letting a helper claim the earlier partial file.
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
	cache.module_bytecode_jobs.clear()
	vm.request_code_cache_completion()
}

// An existing unclaimed job also needs a wakeup after an interrupted helper.
fn (vm &VM) queue_code_cache_job(source &CodeCacheSource) bool {
	parsed := source.parsed
	if parsed.source_text.len > code_cache_completion_source_limit { return false }
	jobs := code_cache_jobs_directory(vm.code_cache_directory)
	path := os.join_path(jobs, source.key + '.job')
	if os.exists(os.join_path(jobs, source.key + '.run')) { return false }
	if os.exists(path) { return true }
	os.mkdir_all(jobs) or { return false }
	temporary := path + '.${os.getpid()}.tmp'
	kind := if parsed.syntax_type == .module { 'module' } else { 'script' }
	os.write_file(temporary, '${kind}\n${parsed.syntax_recursion_depth}\n${parsed.source_text}') or { return false }
	os.rename(temporary, path) or {
		os.rm(temporary) or {}
		return false
	}
	return true
}

pub struct CodeCacheCompletionBatch {
	directory string
	jobs      string
	entries   []string
mut:
	next_entry int
	vm ?&VM
}

// Keep a single listing for a bounded helper batch. The helper checks for
// newly queued jobs after the batch and takes them with a fresh listing.
pub fn new_code_cache_completion_batch(directory string) CodeCacheCompletionBatch {
	jobs := code_cache_jobs_directory(directory)
	return CodeCacheCompletionBatch{directory: directory, jobs: jobs, entries: os.ls(jobs) or { []string{} }}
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

fn (mut batch CodeCacheCompletionBatch) complete_job(key string, path string) ! {
	text := os.read_file(path)!
	kind_end := text.index('\n') or { return error('job') }
	depth_end := text.index_after('\n', kind_end + 1) or { return error('job') }
	kind := if text[..kind_end] == 'module' { SourceType.module } else { SourceType.script }
	depth := u32(text[kind_end + 1..depth_end].int())
	source := text[depth_end + 1..]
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
