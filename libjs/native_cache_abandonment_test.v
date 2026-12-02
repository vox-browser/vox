// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn cached_abandonment_answer(mut vm VM) !Value {
	mut script := Script.parse('function cached(n){return n+2} cached(40)', vm.realm(),
		'cached-answer.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{})
}

fn test_abandoning_compilation_retires_finished_modules_and_preserves_disk_hits() {
	directory := os.join_path(os.temp_dir(), 'vox-abandoned-native-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut seed := VM.create()
	create_simple_execution_context(mut seed)
	seed.enable_native_code_cache(directory, '/usr/bin/clang')!
	assert cached_abandonment_answer(mut seed)!.as_i32() == 42
	assert seed.flush_native_code_cache()!.compiled_executables > 0
	seed.close_native_code()!

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	for index in 0 .. 2 {
		mut module_record := SourceTextModule.parse('export let n=40;export function answer(){return n+2}',
			vm.realm(), 'uncached-${index}.mjs', unsafe { nil })!
		module_record.link(mut vm)!
		assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
		body := module_record.module_executable?
		assert body.instructions.len > 0
		assert vm.native_code_cache_stats().pending_executables > 0
		if index == 0 {
			if _ := vm.flush_native_code_cache() {
				assert false, 'The compiler must fail'
			}
		}
		vm.discard_pending_native_cache_work()
		assert vm.native_code_cache_stats().pending_executables == 0
		assert body.instructions.cap == 0
		answer := module_record.export_value(mut vm, utf16_string('answer'))!
		assert call(mut vm, answer, js_undefined(), [])!.as_i32() == 42
	}
	vm.diagnose_native_code(true)!
	assert cached_abandonment_answer(mut vm)!.as_i32() == 42
	assert vm.diagnose_native_code(false)!.entries > 0
	assert vm.native_code_cache_stats().cache_hits > 0
	assert vm.native_code_cache_stats().compiler_invocations == 0
	vm.close_native_code()!
}
