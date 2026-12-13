// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import libjs
import os
import rand
import time

fn test_native_template_queue_prioritizes_large_held_sources_and_keeps_fifo_progress() {
	if os.getenv('VOX_LIBJS_KEEP_SYNTAX') == '1'
		|| os.getenv('VOX_LIBJS_CODE_CACHE_RETAIN_TEMPLATE_SYNTAX') == '0'
		|| os.getenv('VOX_LIBJS_NATIVE_TEMPLATE_BYTECODE') == '0'
		|| os.getenv('VOX_LIBJS_CODE_CACHE_COMPLETE') == '0' {
		return
	}
	directory := os.join_path(os.temp_dir(), 'vox-native-template-order-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := libjs.VM.create()
	context := libjs.create_simple_execution_context(mut vm)
	vm.enable_code_cache(os.join_path(directory, 'bytecode'))!
	vm.enable_native_code_cache_with_options(os.join_path(directory, 'native'), '/usr/bin/false',
		libjs.NativeCodeCacheOptions{defer_keys_for_new_cache: true})!
	vm.host_wants_code_cache_completion = fn () {}
	defer { vm.close_native_code() or {} }
	mut runtime := &Runtime{agent_vm: vm, realm: vm.realm(), realm_context: context, engine: .libjs}
	for i, padding in [1600, 2400, 4000, 6000] {
		source := 'export function value() { return ${i}; }\n/*' + 'x'.repeat(padding) + '*/'
		mut record := libjs.SourceTextModule.parse(source, vm.realm(), 'template-${i}.mjs',
			unsafe { nil })!
		if i == 1 || i == 2 { vm.reserve_native_template_bytecode(record.parsed) }
		record.link(mut vm)!
		assert record.evaluate(mut vm)!.promise.state == .fulfilled
		runtime.libjs_native_template_jobs_ << &NativeModulePreparationJob{module_record: record}
	}
	now := i64(time.sys_mono_now()) + vm.syntax_idle_ns
	assert runtime.next_native_module_template_job(now, true)? == 0
	assert vm.release_idle_syntax(now) == 2
	for _ in 0 .. native_template_priority_burst {
		assert runtime.next_native_module_template_job(now, true)? == 2
	}
	assert runtime.next_native_module_template_job(now, true)? == 0
	assert runtime.libjs_native_template_jobs_.len == 4
	assert runtime.next_native_module_template_job(now, true)? == 2
	assert runtime.next_native_module_template_job(now + i64(4 * time.second), true)? == 0
}
