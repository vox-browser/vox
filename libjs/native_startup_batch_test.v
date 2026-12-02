module libjs

import os
import rand

fn test_first_background_batch_selects_repeatedly_called_code_and_leaves_other_work_pending() {
	directory := os.join_path(os.temp_dir(), 'vox-native-startup-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/clang')!
	mut script := Script.parse('function hot(n){return n+1} function cold(){return 1} var total=cold(); for(var i=0;i<40;i++) total+=hot(i); total',
		vm.realm(), 'startup-batch.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 821
	mut tier := vm.native_tier?
	mut cache := tier.persistent?
	keys, selected := cache.select_background_batch(tier)!
	assert keys.len == 1 && selected.len == 1
	assert selected[0].name.str() == 'hot'
	compiled := native_compile_library(selected, directory, '/usr/bin/clang')!
	cache.install_batch(mut tier, keys, compiled)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_double() == 821
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 40 && activity.fast_steps > 0
	remaining, _ := cache.select_background_batch(tier)!
	assert remaining.len == 2 && keys[0] !in remaining
	vm.close_native_code()!
}
