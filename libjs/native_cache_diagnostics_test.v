// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn test_pending_cache_diagnostics_are_bounded_read_only_source_identities() {
	directory := os.join_path(os.temp_dir(), 'vox-cache-identities-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	mut script := Script.parse('function named(){return 42}named()', vm.realm(), 'identities.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 10000 })!.as_double() == 42
	before := vm.native_code_cache_stats()
	assert vm.pending_native_code_cache_diagnostics(0).len == 0
	assert vm.pending_native_code_cache_diagnostics(1).len == 1
	entries := vm.pending_native_code_cache_diagnostics(16)
	assert entries.len == 2
	for entry in entries {
		assert entry.key.len == 64 && entry.filename == 'identities.js' && entry.instructions > 0 && entry.scope != ''
	}
	assert entries.any(it.name == 'named')
	after := vm.native_code_cache_stats()
	assert before.cache_misses == after.cache_misses && after.compiler_invocations == 0 && after.pending_executables == 2
	vm.close_native_code()!
}

fn run_native_cache_diagnostic_script(mut vm VM, source string, filename string) !Value {
	mut script := Script.parse(source, vm.realm(), filename, unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 10000 })
}

fn test_lookup_only_cache_executes_hits_and_interprets_misses_without_starting_a_compiler() {
	directory := os.join_path(os.temp_dir(), 'vox-lookup-only-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'function cached(){return 42} cached()'
	mut seed := VM.create()
	create_simple_execution_context(mut seed)
	seed.enable_native_code_cache(directory, '/usr/bin/clang')!
	assert run_native_cache_diagnostic_script(mut seed, source, 'cached.js')!.as_i32() == 42
	assert seed.flush_native_code_cache()!.compiled_executables == 2
	tier := seed.native_tier or { panic('missing native tier') }
	cache := tier.persistent or { panic('missing disk cache') }
	entry := cache.entries.values()[0]
	cache_path := os.join_path(cache.directory, entry.library)
	seed.close_native_code()!

	compiler := os.join_path(directory, 'unexpected-compiler')
	started := os.join_path(directory, 'compiler-started')
	os.write_file(compiler, '#!/bin/sh\ntouch ' + os.quoted_path(started) + '\nexit 1\n')!
	os.chmod(compiler, 0o755)!
	for invalid in [false, true] {
		if invalid { os.write_file(cache_path, 'changed native library')! }
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache_with_options(directory, compiler, NativeCodeCacheOptions{
			lookup_only: true, defer_keys_for_new_cache: true
		})!
		vm.diagnose_native_code(true)!
		assert run_native_cache_diagnostic_script(mut vm, 'function uncached(){throw new Error("cold")} try {uncached()} catch (e) {e.message === "cold"}', 'missing.js')!.as_bool()
		assert run_native_cache_diagnostic_script(mut vm, source, 'cached.js')!.as_i32() == 42
		vm.start_background_native_cache_batch()!
		assert !vm.has_background_native_cache_batch()
		stats := vm.flush_native_code_cache()!
		assert stats.lookup_only && stats.compiler_invocations == 0 && stats.mapped_batches == 0
		assert stats.pending_executables == 0 && stats.compiled_executables == 0
		assert stats.cache_hits == if invalid { 0 } else { 2 }
		assert stats.cache_misses >= 2 && stats.invalid_entries == if invalid { 2 } else { 0 }
		assert (stats.last_error != '') == invalid
		misses := vm.native_code_cache_miss_diagnostics()
		assert misses.any(it.executable.name == 'uncached' && it.executable.filename == 'missing.js'
			&& !it.invalid_record && it.executable.key.len == 64)
		assert misses.filter(it.invalid_record).len == if invalid { 2 } else { 0 }
		assert vm.diagnose_native_code(false)!.entries == if invalid { 0 } else { 2 }
		vm.close_native_code()!
		assert !os.exists(started)
	}
}

fn test_lookup_only_miss_samples_are_bounded_and_deduplicated() {
	directory := os.join_path(os.temp_dir(), 'vox-lookup-only-samples-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/false', NativeCodeCacheOptions{
		lookup_only: true, defer_keys_for_new_cache: true
	})!
	defer { vm.close_native_code() or {} }
	assert run_native_cache_diagnostic_script(mut vm, '42', 'diagnostics-off.js')!.as_i32() == 42
	assert vm.native_code_cache_miss_diagnostics().len == 0
	vm.diagnose_native_code(true)!
	mut script := Script.parse('function uncalled(){return 23}', vm.realm(), 'templates.js', unsafe { nil })!
	mut module_record := SourceTextModule.parse('export function uncalled(){return 23}', vm.realm(),
		'templates.mjs', unsafe { nil })!
	classic := script.prepare_native_function_templates(mut vm, 0, 1)!
	module_result := module_record.prepare_native_function_templates(mut vm, 0, 1)!
	cached_module := module_record.prepare_cached_native_function_templates(mut vm, 0, 1)!
	for preparation in [classic, module_result, cached_module] {
		assert preparation.done && preparation.prepared == 0 && preparation.queued == 0
	}
	for _ in 0 .. 2 {
		assert run_native_cache_diagnostic_script(mut vm, '42', 'duplicate.js')!.as_i32() == 42
	}
	assert vm.native_code_cache_miss_diagnostics().len == 1
	for index in 0 .. native_cache_miss_sample_limit {
		assert run_native_cache_diagnostic_script(mut vm, '42', 'miss-${index}.js')!.as_i32() == 42
	}
	assert vm.native_code_cache_miss_diagnostics().len == native_cache_miss_sample_limit
	stats := vm.flush_native_code_cache()!
	assert stats.cache_misses >= u64(native_cache_miss_sample_limit + 2)
	assert stats.pending_executables == 0 && stats.deferred_key_executables == 0 && stats.last_error == ''
}
