module libjs

import os
import crypto.rand
import crypto.sha256
import platform

const native_site_source_group_limit = 16
const native_site_source_group_bytes = 256 * 1024

pub struct NativeWarmupSource {
pub:
	code string
	filename string
	kind SourceType
	line u32 = 1
}

fn native_site_cache_path(directory string, identity string) string {
	return os.join_path(directory, 'site-v2-' + sha256.hexhash(identity) + '.ready')
}

fn native_site_cache_directory(root string, options NativeCodeCacheOptions) !string {
	base := native_cache_abi_in_scratch()!
	abi := if options.generated_code_identity { sha256.hexhash('native-generated-code-v1:' + base) } else { base }
	return os.join_path(root, abi)
}

pub fn native_site_cache_ready(root string, identity string, options NativeCodeCacheOptions) bool {
	scratch := platform.begin_thread_scratch('LibJS native site readiness')
	defer { scratch.finish() }
	directory := native_site_cache_directory(root, options) or { return false }
	marker := native_site_cache_path(directory, identity)
	if !os.is_file(marker) || os.file_size(marker) > native_site_source_limit * 65 { return false }
	contents := os.read_file(marker) or { return false }
	if contents == '' { return false }
	return native_site_programs_ready(directory, contents.split('\n'))
}

fn native_site_programs_ready(directory string, keys []string) bool {
	mut missing := map[string]bool{}
	for key in keys {
		if !valid_native_digest(key) { return false }
		missing[key] = true
	}
	if use_native_batch_receipts() {
		abi := os.file_name(directory)
		root := os.join_path(directory, native_batch_receipt_directory)
		mut receipts := os.ls(root) or { []string{} }
		// The executable cache installs the last valid receipt by filename.
		// Walking backward finds that same record for each requested key.
		receipts.sort(a > b)
		for filename in receipts {
			lines := read_native_batch_receipt(root, abi, filename) or { continue }
			mut checked_library := false
			for key in lines[4..] {
				if key !in missing { continue }
				if !checked_library {
					if !os.is_file(os.join_path(directory, lines[2])) { return false }
					checked_library = true
				}
				missing.delete(key)
			}
			if missing.len == 0 { return true }
		}
	}
	for key, _ in missing {
		if !native_site_program_exists(directory, key) { return false }
	}
	return true
}

fn native_site_program_exists(directory string, key string) bool {
	if !valid_native_digest(key) { return false }
	path := os.join_path(directory, key + '.json')
	if !os.is_file(path) || os.file_size(path) > 16384 { return false }
	data := os.read_file(path) or { return false }
	record := decode_native_cache_record(data) or { return false }
	return record.key == key && record.abi == os.file_name(directory)
		&& native_lookup_library_name(record.library)
		&& os.is_file(os.join_path(directory, record.library))
}

@[params]
pub struct NativeSiteCompileObserver {
	on_percent ?fn (int)
pub:
	// Reports completed and total source records after a group is published.
	on_progress ?fn (int, int)
}

// Compile detached source records. A fresh realm supplies compiler layouts
// and receives no DOM, fetch callbacks or author execution.
pub fn compile_native_site_cache(root string, identity string, compiler string,
	options NativeCodeCacheOptions, sources []NativeWarmupSource, observer NativeSiteCompileObserver) ! {
	if sources.len > native_site_source_limit {
		return error('Invalid native site source count')
	}
	records := sources.map(NativeSiteSourceRecord{source: it, bytes: it.code.len})
	compile_native_site_records(root, identity, compiler, options, records, 0, '', observer)!
}

fn compile_native_site_records(root string, identity string, compiler string,
	options NativeCodeCacheOptions, sources []NativeSiteSourceRecord, omitted int, omission string,
	observer NativeSiteCompileObserver) ! {
	if options.lookup_only { return error('Native site compilation is disabled in lookup-only mode') }
	if sources.len == 0 || sources.len > native_site_source_limit {
		return error('Invalid native site source count')
	}
	mut keys := []string{cap: sources.len}
	mut failed_programs := 0
	mut unsupported := 0
	mut diagnostics := []string{}
	mut start := 0
	for start < sources.len {
		end := native_site_source_group_end(sources, start)
		progress := NativeSiteGroupProgress{
			start: start
			count: end - start
			total_sources: sources.len
			callback: observer.on_percent
		}
		group := compile_native_site_group(root, compiler, options, sources[start..end], progress)!
		keys << group.keys
		failed_programs += group.failed_programs
		unsupported += group.unsupported
		for diagnostic in group.diagnostics {
			if diagnostics.len == 16 { break }
			diagnostics << diagnostic
		}
		start = end
		progress.report(1, 1)
		if on_progress := observer.on_progress { on_progress(end, sources.len) }
	}
	if omitted > 0 {
		diagnostics << '${omitted} omitted sources: ${omission}'
	}
	if failed_programs > 0 || unsupported > 0 || omitted > 0 {
		return error('Incomplete LibJS site preparation (${failed_programs} unavailable programs, ${unsupported} unsupported templates)\n' + diagnostics.join('\n'))
	}
	// Version 2 certifies complete traversal of the supplied sources. The
	// program keys qualify cache availability without executing author code.
	marker := native_site_cache_path(native_site_cache_directory(root, options)!, identity)
	temporary := marker + '.' + rand.bytes(16)!.hex() + '.tmp'
	defer { os.rm(temporary) or {} }
	os.write_file(temporary, keys.join('\n'))!
	os.mv(temporary, marker)!
}

fn native_site_source_group_end(sources []NativeSiteSourceRecord, start int) int {
	mut end := start + 1
	mut bytes := sources[start].bytes
	for end < sources.len && end - start < native_site_source_group_limit {
		length := sources[end].bytes
		if length > native_site_source_group_bytes - bytes { break }
		bytes += length
		end++
	}
	return end
}

struct NativeSiteCompileGroup {
	keys            []string
	failed_programs int
	unsupported     int
	diagnostics     []string
}

struct NativeSiteGroupProgress {
	start         int
	count         int
	total_sources int
	callback      ?fn (int)
}

fn (progress NativeSiteGroupProgress) report(completed int, total int) {
	if callback := progress.callback {
		// Count finished source groups and the fraction of this group's
		// executable records that have reached disk.
		callback((progress.start * total + progress.count * completed) * 100 / (progress.total_sources * total))
	}
}

// Each group owns its realm, syntax and bytecode until its cache records
// reach disk. Only the marker keys and failure details survive the group.
fn compile_native_site_group(root string, compiler string, options NativeCodeCacheOptions,
	sources []NativeSiteSourceRecord, progress NativeSiteGroupProgress) !NativeSiteCompileGroup {
	work := platform.begin_thread_scratch('LibJS site compiler group')
	defer { work.finish() }
	group := compile_native_site_group_in_workspace(root, compiler, options, sources, progress, work) or {
		work.leave()
		return error_with_code(err.msg().clone(), err.code())
	}
	work.leave()
	return NativeSiteCompileGroup{
		keys: group.keys.map(it.clone())
		failed_programs: group.failed_programs
		unsupported: group.unsupported
		diagnostics: group.diagnostics.map(it.clone())
	}
}

fn compile_native_site_group_in_workspace(root string, compiler string, options NativeCodeCacheOptions,
	sources []NativeSiteSourceRecord, progress NativeSiteGroupProgress, work platform.ThreadScratchScope) !NativeSiteCompileGroup {
	mut vm := VM.create()
	// A detached compiler needs a global binding environment for function
	// templates. It never runs JavaScript or resolves any intrinsic binding.
	mut realm := Realm.create()
	global := Object.create(realm, none)
	realm.global_object = global
	realm.set_global_environment(GlobalEnvironment.create(global, global))
	vm.enable_native_code_cache_with_options(root, compiler, options)!
	defer { vm.close_native_code() or {} }
	mut tier := vm.native_tier or { return error('Missing native tier') }
	mut cache := tier.persistent or { return error('Missing disk cache') }
	mut keys := []string{cap: sources.len}
	mut failed_programs := 0
	mut templates := NativeTemplatePreparation{}
	for record in sources {
		key := prepare_site_record(mut vm, mut cache, realm, record, mut templates) or {
			failed_programs++
			if templates.diagnostics.len < 16 {
				templates.diagnostics << '${record.source.filename}: ${err.msg()}'
			}
			continue
		}
		keys << key
	}
	total := cache.pending.len
	// Detached preparation has no execution profile for prioritizing hot code.
	// Use the same cheaper compiler mode as bulk document batches.
	fast_compile := total > native_startup_batch_functions
	for cache.pending.len > 0 {
		batch_keys, selected := cache.select_batch(vm)!
		cache.publish_native_site_batch(batch_keys, selected, fast_compile)!
		for key in batch_keys { cache.remove_pending_executable(key) }
		if cache.pending.len > 0 && progress.callback != none {
			// The observer can retain data beyond the lifetime of this group.
			work.suspend()
			progress.report(total - cache.pending.len, total)
			work.resume()
		}
	}
	return NativeSiteCompileGroup{
		keys: keys
		failed_programs: failed_programs
		unsupported: templates.unsupported
		diagnostics: templates.diagnostics
	}
}

fn (cache &NativeCodeCache) publish_native_site_batch(keys []string, selected []&Executable, fast_compile bool) ! {
	work := platform.begin_thread_scratch('LibJS site native batch')
	defer { work.finish() }
	build := prepare_native_library(selected, cache.directory, cache.compiler, fast_compile) or {
		work.leave()
		return error_with_code(err.msg().clone(), err.code())
	}
	compiled := build.compile_and_publish(cache.directory, cache.abi, keys) or {
		work.leave()
		return error_with_code(err.msg().clone(), err.code())
	}
	// The detached VM never runs this code. The next visit loads it from disk.
	compiled.close()
}

fn prepare_site_record(mut vm VM, mut cache NativeCodeCache, realm &Realm,
	record &NativeSiteSourceRecord, mut templates NativeTemplatePreparation) !string {
	source := record.load()!
	return prepare_site_program(mut vm, mut cache, realm, source, mut templates)
}

fn prepare_site_program(mut vm VM, mut cache NativeCodeCache, realm &Realm, source NativeWarmupSource,
	mut templates NativeTemplatePreparation) !string {
	parsed := parse_source_with_options(source.code, source.kind, ParseOptions{max_recursion_depth: 256})
	if parsed.reached_recursion_limit { return error('LibJS parser recursion limit reached') }
	if parsed.has_errors() { return error(parsed.diagnostics[0].message) }
	mut context := ExecutionContext.create(0, [], 0)
	context.realm = realm
	context.lexical_environment = Environment(realm.global_environment_record())
	context.variable_environment = context.lexical_environment
	mut script := &Script{realm: realm, filename: source.filename, starting_line: source.line,
		parsed: parsed, is_strict_mode: parsed.is_strict_mode}
	mut module_record := &SourceTextModule{module_realm: realm, module_filename: source.filename,
		parsed: parsed, module_starting_line: source.line}
	context.script_or_module = if source.kind == .module {
		ScriptOrModule.from_module(Module(module_record))
	} else {
		ScriptOrModule.from_script(script)
	}
	vm.push_execution_context_checked(mut context)!
	defer { vm.pop_current_context() }
	executable := if source.kind == .module { module_record.compile_module(mut vm)! } else { script.compile(mut vm)! }
	key := cache.key(executable)
	if key == '' { return error('Missing native program key') }
	exists := if receipt := cache.batch_receipt(key) {
		os.is_file(os.join_path(cache.directory, receipt.library))
	} else { native_site_program_exists(cache.directory, key) }
	if !exists {
		cache.set_pending_executable(key, executable)
	}
	mut index := 0
	for {
		batch := prepare_native_source_templates(mut vm, mut cache, executable, source.filename,
			index, 128, false)!
		templates.unsupported += batch.unsupported
		for diagnostic in batch.diagnostics {
			if templates.diagnostics.len == 16 { break }
			templates.diagnostics << diagnostic
		}
		if batch.done { break }
		index = batch.next_index
	}
	return key
}
