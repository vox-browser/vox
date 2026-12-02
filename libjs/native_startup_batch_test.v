module libjs

import os
import platform
import rand

fn test_first_background_batch_selects_repeatedly_called_code_and_leaves_other_work_pending() {
	directory := os.join_path(os.temp_dir(), 'vox-native-startup-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/clang')!
	source := 'function hot(n){return n+1} function cold(){try{throw {value:1}}catch(error){return error.value}} var total=cold(); for(var i=0;i<40;i++) total+=hot(i); total'
	mut script := Script.parse(source, vm.realm(), 'startup-batch.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 821
	mut tier := vm.native_tier?
	mut cache := tier.persistent?
	keys, selected := cache.select_background_batch(tier)!
	assert keys.len == 1 && selected.len == 1
	assert selected[0].name.str() == 'hot'
	mut storage := platform.new_retained_arena('LibJS startup batch test')
	defer { storage.release() }
	mut first_scope := storage.enter_nested()
	first := cache.prepare_background_batch(tier, storage)!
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
	remaining, _ := cache.select_background_batch(tier)!
	assert remaining.len == 2 && keys[0] !in remaining

	mut second_scope := storage.enter_nested()
	second := cache.prepare_background_batch(tier, storage)!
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
