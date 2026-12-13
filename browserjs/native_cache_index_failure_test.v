module browserjs

import libjs
import os
import rand

fn evaluate_native_index_fixture(mut vm libjs.VM, source string, filename string) !libjs.Value {
	mut script := libjs.Script.parse(source, vm.realm(), filename, unsafe { nil })!
	return vm.run(mut script)
}

fn test_document_flush_keeps_verified_native_entries_after_compiler_failure() {
	directory := os.join_path(os.temp_dir(), 'vox-native-index-failure-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'function plusOne(x){return x+1}plusOne(41)'
	filename := 'https://example.test/cached.js'
	mut seed := libjs.VM.create()
	libjs.create_simple_execution_context(mut seed)
	seed.enable_native_code_cache(directory, '/usr/bin/clang')!
	assert evaluate_native_index_fixture(mut seed, source, filename)!.as_i32() == 42
	assert seed.flush_native_code_cache()!.compiled_executables == 2
	seed.close_native_code()!

	mut vm := libjs.VM.create()
	context := libjs.create_simple_execution_context(mut vm)
	vm.enable_native_code_cache(directory, '/usr/bin/false')!
	mut runtime := &Runtime{
		agent_vm: vm
		realm: vm.realm()
		realm_context: context
		engine: .libjs
		libjs_native_cache_enabled_: true
	}
	assert evaluate_native_index_fixture(mut vm, source, filename)!.as_i32() == 42
	assert vm.native_lookup_stats().learned == 2
	assert evaluate_native_index_fixture(mut vm, '16+7', 'https://example.test/new.js')!.as_i32() == 23
	if _ := vm.flush_native_code_cache() {
		assert false, 'A new body must reach the failing compiler'
	} else {
		runtime.fail_document_native_cache(err)
	}
	assert vm.native_lookup_stats().persisted_records == 0
	runtime.flush_document_native_cache()
	assert vm.native_lookup_stats().persisted_records == 2
	vm.close_native_code()!

	mut reopened := libjs.VM.create()
	libjs.create_simple_execution_context(mut reopened)
	reopened.enable_native_code_cache(directory, '/usr/bin/false')!
	defer { reopened.close_native_code() or {} }
	assert evaluate_native_index_fixture(mut reopened, source, filename)!.as_i32() == 42
	assert reopened.native_lookup_stats().hits == 2
	assert reopened.native_code_cache_stats().cache_misses == 0
	assert reopened.native_code_cache_stats().compiler_invocations == 0
}
