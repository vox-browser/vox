module libjs

import dl
import os
import rand

@[heap]
struct SiteCompileBatches {
mut:
	completed []int
	percent   []int
}

fn test_site_native_warmup_compiles_without_running_scripts_and_reuses_programs() {
	directory := os.join_path(os.temp_dir(), 'vox-site-warmup-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	address := 'https://example.test/list/'
	options := NativeCodeCacheOptions{}
	mut classic := 'if (!globalThis.loaded) throw 1; function answer() { return 42 }; answer();'
	for i in 0 .. 256 {
		classic += 'function staged${i}() { return ${i}; }'
	}
	classic += 'function lateClass() { class Held { field = 40; static { globalThis.staticRuns++; } } return new Held().field + staticRuns; }'
	module_source := 'import { x } from "./dependency.js"; export const value = x;'
	assert !native_site_cache_ready(directory, address, options)
	mut batches := &SiteCompileBatches{}
	mut sources := [
		NativeWarmupSource{code: classic, filename: address, line: 4},
		NativeWarmupSource{code: module_source, filename: address + 'entry.js', kind: .module},
	]
	for i in 0 .. 16 {
		sources << NativeWarmupSource{ code: 'const value = ${i};', filename: address + '${i}.js' }
	}
	compile_native_site_cache(directory, address, 'clang', options, sources,
		on_progress: fn [mut batches] (completed int, total int) {
			assert total == 18
			batches.completed << completed
		}
		on_percent: fn [mut batches] (percent int) {
			assert batches.percent.len == 0 || batches.percent.last() <= percent
			batches.percent << percent
		}
	)!
	assert batches.completed == [16, 18]
	assert batches.percent.first() > 0 && batches.percent.first() < 16 * 100 / 18
	assert batches.percent.last() == 100
	assert native_site_cache_ready(directory, address, options)
	assert !native_site_cache_ready(directory, address + 'other/', options)

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut setup := Script.parse('globalThis.loaded = true; globalThis.staticRuns = 0;', vm.realm(), '<setup>', unsafe { nil })!
	vm.run_with_limits(mut setup, ExecutionLimits{})!
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	vm.diagnose_native_code(true)!
	mut script := Script.parse(classic, vm.realm(), address, unsafe { nil })!
	script.starting_line = 4
	assert vm.run_with_limits(mut script, ExecutionLimits{})!.as_double() == 42
	assert vm.native_code_cache_stats().cache_hits == 2
	assert vm.global_object().get(mut vm, PropertyName.from_str('staticRuns'))!.as_double() == 0
	for i in [127, 254, 255] {
		body := vm.global_object().get(mut vm, PropertyName.from_str('staged${i}'))!
		assert call(mut vm, body, js_undefined(), [])!.as_double() == i
	}
	late_class := vm.global_object().get(mut vm, PropertyName.from_str('lateClass'))!
	assert call(mut vm, late_class, js_undefined(), [])!.as_double() == 41
	stats := vm.flush_native_code_cache()!
	assert stats.cache_hits == 9 && stats.cache_misses == 0 && stats.compiler_invocations == 0
	assert vm.diagnose_native_code(false)!.entries == 9
	vm.close_native_code()!

	cache := native_site_cache_directory(directory, options)!
	marker := native_site_cache_path(cache, address)
	key := os.read_file(marker)!.split('\n')[0]
	if use_native_batch_receipts() {
		mut published := NativeCodeCache{directory: cache, abi: os.file_name(cache)}
		record := published.batch_receipt(key) or { panic('missing native site program receipt') }
		os.rm(os.join_path(cache, record.library))!
	} else {
		os.rm(os.join_path(cache, key + '.json'))!
	}
	assert !native_site_cache_ready(directory, address, options)
}

fn test_native_site_readiness_checks_the_selected_batch_library() {
	if !use_native_batch_receipts() { return }
	root := os.join_path(os.temp_dir(), 'vox-site-batch-readiness-' + rand.uuid_v4())
	defer { os.rmdir_all(root) or {} }
	abi := 'a'.repeat(64)
	directory := os.join_path(root, abi)
	os.mkdir_all(directory)!
	key := 'b'.repeat(64)
	for prefix in ['c', 'd'] {
		library := prefix.repeat(64) + dl.dl_ext
		os.write_file(os.join_path(directory, library), '')!
		publish_native_batch_receipt(directory, abi, library, 'e'.repeat(64), [key])!
	}
	mut cache := NativeCodeCache{directory: directory, abi: abi}
	chosen := cache.batch_receipt(key) or { panic('missing batch receipt') }
	assert native_site_programs_ready(directory, [key])
	os.rm(os.join_path(directory, chosen.library))!
	assert !native_site_programs_ready(directory, [key])
}

fn test_native_site_groups_bound_source_bytes_and_keep_large_records_whole() {
	half := ' '.repeat(native_site_source_group_bytes / 2)
	sources := [
		NativeSiteSourceRecord{bytes: half.len},
		NativeSiteSourceRecord{bytes: half.len},
		NativeSiteSourceRecord{bytes: half.len * 3},
		NativeSiteSourceRecord{bytes: 1},
	]
	assert native_site_source_group_end(sources, 0) == 2
	assert native_site_source_group_end(sources, 2) == 3
	assert native_site_source_group_end(sources, 3) == 4
}

fn test_invalid_script_leaves_site_cold() {
	directory := os.join_path(os.temp_dir(), 'vox-site-cold-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	address := 'https://example.test/'
	supported := 'function answer() { return 42 } answer();'
	if _ := compile_native_site_cache(directory, address, 'clang', NativeCodeCacheOptions{}, [
		NativeWarmupSource{code: 'const = 1;', filename: address + 'invalid.js'},
		NativeWarmupSource{code: supported, filename: address},
	]) {
		assert false
	} else {
		assert err.msg().contains('1 unavailable programs, 0 unsupported templates')
		assert err.msg().contains('invalid.js:')
	}
	assert !native_site_cache_ready(directory, address, NativeCodeCacheOptions{})
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	mut script := Script.parse(supported, vm.realm(), address, unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{})!.as_double() == 42
	stats := vm.flush_native_code_cache()!
	assert stats.cache_hits == 2 && stats.cache_misses == 0 && stats.compiler_invocations == 0
	vm.close_native_code()!
}
