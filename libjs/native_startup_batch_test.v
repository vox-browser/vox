module libjs

import os
import platform
import rand
import strings
import time

fn test_native_startup_work_score_bounds_the_bytecode_length_weight() {
	assert native_startup_score(100, 10, false) == 100
	assert native_startup_score(100, 10, true) == 1000
	assert native_startup_score(100, native_startup_batch_instructions, true) == 100 * native_startup_body_weight_limit
	assert native_startup_score(~u64(0) - 1, 2, true) == ~u64(0)
}

fn test_native_startup_score_applies_before_and_after_key_resolution() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut cache := &NativeCodeCache{collect_cold_executables: true}
	mut tier := &NativeTier{persistent: cache}
	for index in 0 .. native_startup_batch_functions + 1 {
		long_body := index == native_startup_batch_functions
		mut instructions := []Instruction{len: if long_body { 64 } else { 1 }, init: Instruction{op: .nop}}
		instructions << Instruction{op: .end, lhs: Operand.constant(0)}
		executable := &Executable{
			instructions: instructions
			bytecode_length: u32(instructions.len)
			registers_and_locals_count: reserved_register_count
			constants: [Value.from_i32(index)]
			native_cache_scope: 'startup-${index}'
		}
		cache.keys[voidptr(executable)] = ''
		cache.cold_executables << executable
		tier.entry_cache << NativeEntryCacheSlot{executable: executable, interpreted_calls: if long_body { u64(8) } else { 40 }}
	}
	long_body := tier.entry_cache.last().executable
	count := cache.prioritize_cold_native_cache_keys(tier, native_initial_startup_calls)
	assert count == native_startup_batch_functions
	assert cache.cold_executables[..count].any(voidptr(it) == voidptr(long_body)) == native_cache_startup_work_score
	for index, executable in cache.cold_executables {
		key := 'cache-${index}'
		cache.pending[key] = executable
		cache.keys[voidptr(executable)] = key
	}
	_, selected, _ := cache.select_hot_native_cache_batch(vm, tier, native_initial_startup_calls)!
	assert selected.len == native_startup_batch_functions
	assert selected.any(voidptr(it) == voidptr(long_body)) == native_cache_startup_work_score
}

fn test_first_background_batch_selects_repeatedly_called_code_and_leaves_other_work_pending() {
	directory := os.join_path(os.temp_dir(), 'vox-native-startup-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.enable_native_code_cache(directory, '/usr/bin/clang')!
	source := 'function hot(n){return n+1} function cold(){try{throw {value:1}}catch(error){return error.value}} var total=cold(); for(var i=0;i<40;i++) total+=hot(i); total'
	mut script := Script.parse(source, vm.realm(), 'startup-batch.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 821
	mut tier := vm.native_tier?
	mut cache := tier.persistent?
	diagnose_validation_cache_for_testing(true)
	defer { diagnose_validation_cache_for_testing(false) }
	keys, selected := cache.select_background_batch(vm, tier)!
	validation := diagnose_validation_cache_for_testing(false)
	assert validation.hits == 0 && validation.misses == 0
	assert keys.len == 1 && selected.len == 1
	assert selected[0].name.str() == 'hot'
	mut storage := platform.new_retained_arena('LibJS startup batch test')
	defer { storage.release() }
	mut first_scope := storage.enter_nested()
	first := cache.prepare_background_batch(vm, tier, storage, 0)!
	first_scope.finish()
	defer { first.build.discard() }
	assert first.build.optimization == .optimized
	fast_variant := prepare_native_library(selected, cache.directory, cache.compiler, true)!
	defer { fast_variant.discard() }
	assert fast_variant.stats.library != first.build.stats.library
	$if macos && arm64 {
		assert fast_variant.optimization == .fast_isel
		plain_variant := prepare_native_library(selected, cache.directory, '/usr/bin/false', true)!
		defer { plain_variant.discard() }
		assert plain_variant.optimization == .unoptimized
		assert plain_variant.stats.library != fast_variant.stats.library
	} $else {
		assert fast_variant.optimization == .unoptimized
	}
	compiled := first.build.compile_and_publish(first.directory, first.abi, first.keys)!
	cache.install_batch(mut tier, keys, compiled)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_double() == 821
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 40 && activity.fast_steps > 0
	diagnose_validation_cache_for_testing(true)
	remaining, _ := cache.select_background_batch(vm, tier)!
	bulk_validation := diagnose_validation_cache_for_testing(false)
	assert bulk_validation.hits == 0 && bulk_validation.misses == 0
	assert remaining.len == 2 && keys[0] !in remaining

	mut second_scope := storage.enter_nested()
	second := cache.prepare_background_batch(vm, tier, storage, 0)!
	second_scope.finish()
	defer { second.build.discard() }
	assert second.build.optimization == fast_variant.optimization
	finished := second.build.compile_and_publish(second.directory, second.abi, second.keys)!
	cache.install_batch(mut tier, second.keys, finished)!
	assert vm.native_code_cache_stats().pending_executables == 0
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_double() == 821
	assert vm.diagnose_native_code(false)!.entries == 42
	vm.close_native_code()!

	mut revisit := VM.create()
	create_simple_execution_context(mut revisit)
	revisit.enable_native_code_cache(directory, '/usr/bin/false')!
	revisit.diagnose_native_code(true)!
	mut cached := Script.parse(source, revisit.realm(), 'startup-batch.js', unsafe { nil })!
	assert revisit.run(mut cached)!.as_double() == 821
	assert revisit.native_code_cache_stats().cache_hits == 3
	cached_activity := revisit.diagnose_native_code(false)!
	assert cached_activity.entries == 42
	assert cached_activity.fast_steps > 0 && cached_activity.slow_steps > 0
	revisit.close_native_code()!
}

fn test_cold_cache_resolves_hot_functions_before_the_rest_of_the_initial_queue() {
	directory := os.join_path(os.temp_dir(), 'vox-native-deferred-startup-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	mut background := ''
	for index in 0 .. cold_native_cache_key_batch_size + 16 {
		background += 'function unused${index}(){return ${index}} unused${index}();\n'
	}
	mut delayed := Script.parse(background, vm.realm(), 'background.js', unsafe { nil })!
	vm.run(mut delayed)!
	assert !vm.has_eager_native_startup_work()
	source := 'function startupHot(n){return n+3} for(var i=0;i<40;i++) startupHot(i); startupHot(39)'
	mut startup := Script.parse(source, vm.realm(), 'startup.js', unsafe { nil })!
	assert vm.run(mut startup)!.as_i32() == 42
	before := vm.native_code_cache_stats()
	assert before.deferred_key_executables > cold_native_cache_key_batch_size
	assert before.cache_misses == 0
	mut tier := vm.native_tier?
	mut cache := tier.persistent?
	assert vm.has_eager_native_startup_work() == (
		eager_native_startup_enabled(native_cache_eager_startup_setting, cache.arm64_runner, cache.compiler))
	assert tier.resolve_startup_native_cache_keys()
	assert !vm.has_eager_native_startup_work()
	assert vm.native_code_cache_stats().deferred_key_executables == before.deferred_key_executables - 1
	mut storage := platform.new_retained_arena('LibJS cold startup batch test')
	defer { storage.release() }
	mut scope := storage.enter_nested()
	batch := cache.prepare_background_batch(vm, tier, storage, 0)!
	scope.finish()
	defer { batch.build.discard() }
	assert batch.keys.len == 1
	assert cache.pending[batch.keys[0]]!.name.str() == 'startupHot'
	mut late := Script.parse('1+8', vm.realm(), 'late-startup.js', unsafe { nil })!
	assert vm.run(mut late)!.as_i32() == 9
	assert vm.native_code_cache_stats().deferred_key_executables == before.deferred_key_executables
	assert vm.native_code_cache_stats().cache_misses == 1
	compiled := batch.build.compile_and_publish(batch.directory, batch.abi, batch.keys)!
	cache.install_batch(mut tier, batch.keys, compiled)!
	assert vm.native_code_cache_stats().deferred_key_executables == before.deferred_key_executables
	vm.diagnose_native_code(true)!
	assert vm.run(mut startup)!.as_i32() == 42
	assert vm.diagnose_native_code(false)!.entries == 41
	assert !tier.resolve_background_native_cache_keys()
	assert tier.resolve_background_native_cache_keys()
	assert vm.native_code_cache_stats().deferred_key_executables == 0
	assert cache.pending.len >= cold_native_cache_key_batch_size
	vm.close_native_code()!

	mut revisit := VM.create()
	create_simple_execution_context(mut revisit)
	revisit.enable_native_code_cache(directory, '/usr/bin/false')!
	revisit.diagnose_native_code(true)!
	mut cached := Script.parse(source, revisit.realm(), 'startup.js', unsafe { nil })!
	assert revisit.run(mut cached)!.as_i32() == 42
	assert revisit.native_code_cache_stats().cache_hits == 1
	assert revisit.diagnose_native_code(false)!.entries == 41
	revisit.close_native_code()!
}

fn test_eager_batches_compile_later_hot_bodies_before_draining_cold_keys() {
	if native_cache_eager_startup_setting != '1' || !native_cache_prioritize_startup { return }
	directory := os.join_path(os.temp_dir(), 'vox-native-eager-batches-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	mut cold_source := ''
	for index in 0 .. cold_native_cache_key_batch_size + 16 {
		cold_source += 'function cold${index}(){return ${index}} cold${index}();\n'
	}
	mut cold := Script.parse(cold_source, vm.realm(), 'eager-cold.js', unsafe { nil })!
	vm.run(mut cold)!

	for index in 0 .. native_eager_startup_batch_limit + 1 {
		source := 'function hot${index}(n){return n+${index}} for(var x=0;x<40;x++) hot${index}(x); hot${index}(40)'
		mut script := Script.parse(source, vm.realm(), 'eager-phase-${index}.js', unsafe { nil })!
		assert vm.run(mut script)!.as_i32() == 40 + index
		before := vm.native_code_cache_stats()
		assert before.compiled_executables == u64(index)
		assert before.deferred_key_executables > cold_native_cache_key_batch_size
		if index == native_eager_startup_batch_limit {
			assert !vm.has_eager_native_startup_work()
			vm.start_eager_native_startup_batch()!
			assert !vm.has_background_native_cache_batch()
			break
		}

		assert vm.has_eager_native_startup_work()
		vm.start_eager_native_startup_batch()!
		assert vm.has_background_native_cache_batch()
		tier := vm.native_tier?
		cache := tier.persistent?
		batch := cache.background_batch?
		assert batch.build.optimization != .optimized
		deadline := time.sys_mono_now() + 6 * time.second
		for time.sys_mono_now() < deadline {
			platform.pump_native_events(0.01)
			if vm.poll_background_native_cache_batch()! { break }
		}
		assert !vm.has_background_native_cache_batch()
		after := vm.native_code_cache_stats()
		assert after.compiled_executables == before.compiled_executables + 1
		assert after.deferred_key_executables == before.deferred_key_executables - 1
		assert after.eager_selected_bodies == after.compiled_executables
		assert after.eager_selected_instructions == after.compiled_instructions
		vm.diagnose_native_code(true)!
		assert vm.run(mut script)!.as_i32() == 40 + index
		assert vm.diagnose_native_code(false)!.entries == 41
	}
	vm.close_native_code()!
}

fn test_eager_startup_default_requires_the_packaged_mapping_path() {
	assert eager_native_startup_enabled('1', '', '/usr/bin/false')
	assert !eager_native_startup_enabled('0', 'packaged runner', '/usr/bin/clang')
	assert !eager_native_startup_enabled('', '', '/usr/bin/clang')
	assert !eager_native_startup_enabled('', 'packaged runner', '/usr/bin/false')
	$if macos && arm64 {
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		assert eager_native_startup_enabled('', 'packaged runner', '/usr/bin/clang') ==
			(native_arm64_jit_enabled && native_compiler_arm64_object && use_native_arm64_batch_tables())
	}
}

fn test_quiet_hot_batch_promotes_later_calls_once_before_draining() {
	$if macos && arm64 {
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		directory := os.join_path(os.temp_dir(), 'vox-native-quiet-hot-' + rand.uuid_v4())
		defer { os.rmdir_all(directory) or {} }
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
			defer_keys_for_new_cache: true
		})!
		defer { vm.close_native_code() or {} }
		mut tier := vm.native_tier?
		original := tier.persistent?
		asset := os.join_path(directory, 'packaged-runner')
		os.write_file(asset, '')!
		mut cache := &NativeCodeCache{
			...*original
			arm64_runner: asset
			packaged_compiler: PackagedNativeCompiler{object: asset}
		}
		tier.persistent = cache
		mut source := strings.new_builder(24_000)
		for index in 0 .. 2 * cold_native_cache_key_batch_size + 16 {
			source.writeln('function nextBody${index}(){return ${index}} nextBody${index}();')
		}
		source.writeln('function laterHot(x){return x+2} for(var i=0;i<60;i++) laterHot(i); laterHot(40)')
		mut script := Script.parse(source.str(), vm.realm(), 'quiet-hot-batch.js', unsafe { nil })!
		assert vm.run(mut script)!.as_i32() == 42
		before := vm.native_code_cache_stats().deferred_key_executables
		assert before > 2 * cold_native_cache_key_batch_size
		assert !tier.resolve_quiet_hot_native_batch()
		cache.eager_startup_batches = 1
		cache.stats.compiled_executables = 1
		expected := os.getenv('VOX_LIBJS_NATIVE_CACHE_QUIET_HOT_BATCH') == '1' && native_cache_map_quiet_startup
			&& native_cache_prioritize_startup && cache.can_map_packaged_batches()
		assert tier.resolve_quiet_hot_native_batch() == expected
		assert cache.collect_cold_executables
		assert vm.native_code_cache_stats().deferred_key_executables == before - int(expected)
		if expected {
			_, selected, _ := cache.select_hot_native_cache_batch(vm, tier, native_eager_startup_calls)!
			assert selected.len == 1 && selected[0].name.str() == 'laterHot'
		}
		assert !tier.resolve_quiet_hot_native_batch()
		assert !tier.resolve_background_native_cache_keys()
		assert !cache.collect_cold_executables
		assert vm.native_code_cache_stats().deferred_key_executables == before - int(expected) - cold_native_cache_key_batch_size
	}
}

fn test_packaged_compiler_can_start_a_full_batch_before_resolving_later_keys() {
	$if macos && arm64 {
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		directory := os.join_path(os.temp_dir(), 'vox-native-resolved-batch-' + rand.uuid_v4())
		defer { os.rmdir_all(directory) or {} }
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
			defer_keys_for_new_cache: true
		})!
		defer { vm.close_native_code() or {} }
		mut tier := vm.native_tier?
		original := tier.persistent?
		asset := os.join_path(directory, 'packaged-runner')
		os.write_file(asset, '')!
		mut cache := &NativeCodeCache{
			...*original
			arm64_runner: asset
			packaged_compiler: PackagedNativeCompiler{object: asset}
		}
		tier.persistent = cache
		mut source := strings.new_builder(24_000)
		for index in 0 .. 2 * cold_native_cache_key_batch_size + 16 {
			source.writeln('function candidate${index}(){return ${index}} candidate${index}();')
		}
		mut script := Script.parse(source.str(), vm.realm(), 'native-resolved-batch.js', unsafe { nil })!
		vm.run(mut script)!
		before := vm.native_code_cache_stats()
		assert before.deferred_key_executables > 2 * cold_native_cache_key_batch_size
		assert cache.pending.len == 0
		ready := tier.resolve_background_native_cache_keys()
		assert ready == (native_cache_stream_cold_keys && native_cache_map_quiet_startup
			&& cache.can_map_packaged_batches())
		assert cache.pending.len == cold_native_cache_key_batch_size
		remaining := vm.native_code_cache_stats().deferred_key_executables
		assert remaining == before.deferred_key_executables - cold_native_cache_key_batch_size
		_, selected := cache.select_background_batch(vm, tier)!
		assert selected.len == native_batch_receipt_limit
		os.rm(asset)!
		assert !tier.resolve_background_native_cache_keys()
		assert vm.native_code_cache_stats().deferred_key_executables == remaining - cold_native_cache_key_batch_size
		assert tier.resolve_background_native_cache_keys()
		assert vm.native_code_cache_stats().deferred_key_executables == 0
	}
}

fn create_startup_test_compiler(directory string) !PackagedNativeCompiler {
	runner_source := os.join_path(directory, 'runner.c')
	runner := os.join_path(directory, 'runner.dylib')
	object := os.join_path(directory, 'runner.o')
	write_native_bulk_runner_source(runner_source)!
	run_native_compiler(['/usr/bin/clang', '-O2', '-std=c11', '-fno-strict-aliasing',
		'-c', runner_source, '-o', object])!
	run_native_compiler(['/usr/bin/clang', '-dynamiclib', '-Wl,-exported_symbol,_vox_arm64_bulk_dispatch',
		object, '-o', runner])!
	mut preamble := strings.new_builder(16_384)
	write_native_preamble(mut preamble, true, true)
	return PackagedNativeCompiler{preamble: preamble.str(), object: object, arm64: runner}
}

fn test_idle_script_boundary_installs_hot_code_before_the_next_entry() {
	$if macos && arm64 {
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		if !eager_native_startup_enabled(native_cache_eager_startup_setting, 'runner', '/usr/bin/clang')
			|| !native_cache_prioritize_startup || native_regenerate_packaged_preamble { return }
		root := os.join_path(os.temp_dir(), 'vox-eager-boundary-' + rand.uuid_v4())
		os.mkdir_all(root)!
		defer { os.rmdir_all(root) or {} }
		compiler := create_startup_test_compiler(root)!
		for broken_runner in [false, true] {
			check_eager_script_boundary(os.join_path(root, '${broken_runner}'), compiler, broken_runner)!
		}
	}
}

fn check_eager_script_boundary(directory string, compiler PackagedNativeCompiler, broken_runner bool) ! {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	defer { vm.close_native_code() or {} }
	mut tier := vm.native_tier or { return error('Missing native tier') }
	original := tier.persistent or { return error('Missing native cache') }
	runner := if broken_runner { compiler.object } else { compiler.arm64 }
	mut cache := &NativeCodeCache{
		...*original
		arm64_runner: runner
		packaged_compiler: PackagedNativeCompiler{...compiler, arm64: runner}
	}
	tier.persistent = cache
	mut source := strings.new_builder(16_384)
	for index in 0 .. cold_native_cache_key_batch_size + 16 {
		source.writeln('function cold${index}(){return ${index}} cold${index}();')
	}
	mut cold := Script.parse(source.str(), vm.realm(), 'boundary-cold.js', unsafe { nil })!
	vm.run(mut cold)!
	hot_source := 'function boundaryHot(n) { return n + 2 } for(var i=0;i<40;i++) boundaryHot(i); boundaryHot(40)'
	mut hot := Script.parse(hot_source, vm.realm(), 'boundary-hot.js', unsafe { nil })!
	assert vm.run(mut hot)!.as_i32() == 42
	assert vm.has_eager_native_startup_work()
	before := vm.native_code_cache_stats()
	vm.map_eager_native_startup_at_boundary()
	assert !vm.has_background_native_cache_batch()
	after := vm.native_code_cache_stats()
	assert after.deferred_key_executables == before.deferred_key_executables - 1
	assert after.compiler_invocations == 0
	assert cache.eager_boundary_mapping_failed == broken_runner
	assert after.eager_boundary_batches == u64(!broken_runner)
	assert after.mapped_batches == u64(!broken_runner)
	if broken_runner { assert cache.pending.len == 1 }
	vm.diagnose_native_code(true)!
	assert vm.run(mut hot)!.as_i32() == 42
	assert vm.diagnose_native_code(false)!.entries == if broken_runner { u64(0) } else { u64(41) }
	if !broken_runner {
		mut revisit := VM.create()
		create_simple_execution_context(mut revisit)
		revisit.enable_native_code_cache(directory, '/usr/bin/false')!
		defer { revisit.close_native_code() or {} }
		mut revisit_tier := revisit.native_tier or { return error('Missing revisit tier') }
		revisit_cache := revisit_tier.persistent or { return error('Missing revisit cache') }
		revisit_tier.persistent = &NativeCodeCache{...*revisit_cache, arm64_runner: compiler.arm64}
		revisit.diagnose_native_code(true)!
		mut cached := Script.parse(hot_source, revisit.realm(), 'boundary-hot.js', unsafe { nil })!
		assert revisit.run(mut cached)!.as_i32() == 42
		assert revisit.native_code_cache_stats().cache_hits == 1
		assert revisit.diagnose_native_code(false)!.entries == 41
	}
}

fn test_quiet_startup_maps_its_first_small_batch_with_the_packaged_runner() {
	$if macos && arm64 {
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		directory := os.join_path(os.temp_dir(), 'vox-native-quiet-startup-' + rand.uuid_v4())
		defer { os.rmdir_all(directory) or {} }
		os.mkdir_all(directory)!
		compiler := create_startup_test_compiler(directory)!

		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.use_immutable_compiler_executables(true)!
		vm.enable_native_code_cache(directory, '/usr/bin/clang')!
		defer { vm.close_native_code() or {} }
		mut tier := vm.native_tier?
		original := tier.persistent?
		mut cache := &NativeCodeCache{
			...*original
			arm64_runner: compiler.arm64
			packaged_compiler: compiler
		}
		tier.persistent = cache
		mut script := Script.parse('function hot(x) { return x + 1 } hot(1); hot(41);', vm.realm(),
			'quiet-startup.js', unsafe { nil })!
		assert vm.run(mut script)!.as_i32() == 42
		mut storage := platform.new_retained_arena('LibJS quiet startup test')
		defer { storage.release() }
		mut scope := storage.enter_nested()
		batch := cache.prepare_background_batch(vm, tier, storage, 0)!
		scope.finish()
		defer { batch.build.discard() }
		assert batch.keys.len == 1
		hot := cache.pending[batch.keys[0]]!
		assert hot.name.str() == 'hot'
		expected_mapped := native_cache_map_quiet_startup && !native_regenerate_packaged_preamble
			&& native_packaged_arm64_batches_enabled(compiler.arm64, cache.compiler)
		assert batch.build.optimization == (if expected_mapped { NativeLibraryOptimization.fast_isel } else { .optimized })
		if expected_mapped && native_arm64_lazy_staging {
			assert batch.build.arm64_image.len > 0
			assert batch.build.arm64_image_digest == native_cache_digest_bytes(batch.build.arm64_image)
			assert (batch.build.job != '') == native_arm64_stage_mapped_jobs
		}
		compiled := batch.build.compile_and_publish(batch.directory, batch.abi, batch.keys)!
		assert (compiled.mapping != unsafe { nil }) == expected_mapped
		cache.install_batch(mut tier, batch.keys, compiled)!
		stats := vm.native_code_cache_stats()
		assert stats.mapped_batches == u64(expected_mapped)
		assert stats.compiler_invocations == u64(!expected_mapped)
		vm.diagnose_native_code(true)!
		assert vm.run(mut script)!.as_i32() == 42
		activity := vm.diagnose_native_code(false)!
		assert activity.entries == 2 && activity.fast_steps > 0
		if expected_mapped && native_arm64_lazy_staging {
			fallback := NativeLibraryBuild{
				...batch.build
				job: ''
				arm64_runner: os.join_path(directory, 'missing.dylib')
				stats: NativeCodeStats{...batch.build.stats, library: os.join_path(cache.directory, 'f'.repeat(64) + '.dylib')}
			}
			linked := fallback.compile_and_publish(batch.directory, batch.abi, batch.keys)!
			assert linked.mapping == unsafe { nil }
			assert os.is_file(linked.stats.library)
			assert !os.ls(cache.directory)!.any(it.starts_with('.compile-'))
			cache.pending[batch.keys[0]] = hot
			cache.install_batch(mut tier, batch.keys, linked)!
			assert voidptr(tier.entries[voidptr(hot)]!) == voidptr(linked.entries[0])
			assert vm.native_code_cache_stats().compiler_invocations == 1
			vm.diagnose_native_code(true)!
			assert vm.run(mut script)!.as_i32() == 42
			assert vm.diagnose_native_code(false)!.entries == 2
		}
	}
}

fn test_eager_startup_can_install_a_repeated_loop_before_sixteen_calls() {
	$if macos && arm64 {
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		if native_eager_startup_batch_limit < 2 || !native_cache_prioritize_startup
			|| !native_cache_startup_work_score || !native_cache_startup_measured_work
			|| !eager_native_startup_enabled(native_cache_eager_startup_setting, 'runner', '/usr/bin/clang')
			|| native_regenerate_packaged_preamble { return }
		root := os.join_path(os.temp_dir(), 'vox-eager-work-' + rand.uuid_v4())
		os.mkdir_all(root)!
		defer { os.rmdir_all(root) or {} }
		compiler := create_startup_test_compiler(root)!
		for resolve_before_boundary in [false, true] {
			check_eager_work_loop(os.join_path(root, '${resolve_before_boundary}'), compiler,
				resolve_before_boundary)!
		}
	}
}

fn check_eager_work_loop(directory string, compiler PackagedNativeCompiler, resolve_before_boundary bool) ! {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache_with_options(directory, '/usr/bin/clang', NativeCodeCacheOptions{
		defer_keys_for_new_cache: true
	})!
	defer { vm.close_native_code() or {} }
	mut tier := vm.native_tier or { return error('Missing native tier') }
	original := tier.persistent or { return error('Missing native cache') }
	mut cache := &NativeCodeCache{
		...*original
		arm64_runner: compiler.arm64
		packaged_compiler: compiler
		measure_startup_work: true
	}
	tier.persistent = cache
	mut source := strings.new_builder(16_384)
	for index in 0 .. cold_native_cache_key_batch_size + 16 {
		source.writeln('function cold${index}(){return ${index}} cold${index}();')
	}
	source.writeln('for(let i=0;i<20;i++) cold0();')
	mut cold := Script.parse(source.str(), vm.realm(), 'eager-work-cold.js', unsafe { nil })!
	vm.run(mut cold)!
	vm.map_eager_native_startup_at_boundary()
	assert cache.eager_startup_batches == 1 && !vm.has_eager_native_startup_work()
	mut repeated := Script.parse('function repeated(n) {
		let sum = 0;
		for (let i=0; i<n; i++) sum += i & 7;
		return sum;
	}
	repeated(512); repeated(512);', vm.realm(), 'eager-work-loop.js', unsafe { nil })!
	assert vm.run_with_limits(mut repeated, ExecutionLimits{max_instructions: 100_000})!.as_i32() == 1792
	assert vm.has_eager_native_startup_work() == native_cache_eager_work_eligibility
	if resolve_before_boundary {
		priority := cache.prioritize_cold_native_cache_keys(tier, native_initial_startup_calls)
		assert priority == 1
		tier.resolve_native_cache_key_queue(priority, true)
		assert cache.pending.len == 1
	}
	vm.map_eager_native_startup_at_boundary()
	assert cache.stats.startup_work_selected_bodies == u64(native_cache_eager_work_eligibility)
	assert cache.eager_startup_batches == if native_cache_eager_work_eligibility { 2 } else { 1 }
	assert cache.stats.compiler_invocations == 0
	vm.diagnose_native_code(true)!
	mut invoke := Script.parse('repeated(512)', vm.realm(), 'eager-work-invoke.js', unsafe { nil })!
	assert vm.run_with_limits(mut invoke, ExecutionLimits{max_instructions: 100_000})!.as_i32() == 1792
	assert vm.diagnose_native_code(false)!.entries == u64(native_cache_eager_work_eligibility)
}
