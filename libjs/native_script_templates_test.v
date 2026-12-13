// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn test_classic_templates_warm_uncalled_callbacks_without_author_effects() {
	compiler := os.find_abs_path_of_executable('clang') or { return }
	for defer_keys in [false, true] {
		check_classic_template_reuse(compiler, defer_keys)!
	}
}

fn check_classic_template_reuse(compiler string, defer_keys bool) ! {
	directory := os.join_path(os.temp_dir(), 'vox-native-script-templates-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'globalThis.effects = 1;
		globalThis.makeLater = (increment) => () => { effects += increment; return effects; };'
	effects := PropertyName.from_str('effects')
	mut seed := VM.create()
	create_simple_execution_context(mut seed)
	options := NativeCodeCacheOptions{defer_keys_for_new_cache: defer_keys}
	seed.enable_native_code_cache_with_options(directory, compiler, options)!
	mut cold_script := Script.parse(source, seed.realm(), 'classic.js', unsafe { nil })!
	assert seed.can_prepare_native_script_templates(cold_script)
	first := cold_script.prepare_native_function_templates(mut seed, 0, 1)!
	assert first.prepared == 1 && !first.done && first.unsupported == 0
	last := cold_script.prepare_native_function_templates(mut seed, first.next_index, 1)!
	assert last.prepared == 1 && last.done && last.unsupported == 0
	assert seed.global_object().get(mut seed, effects)!.is_undefined()
	assert seed.interpreter_stack().depth() == 0
	seed.run(mut cold_script)!
	assert seed.global_object().get(mut seed, effects)!.as_i32() == 1
	compiled := seed.flush_native_code_cache()!
	assert compiled.compiled_executables == 3 && compiled.pending_executables == 0
	assert seed.can_prepare_native_script_templates(cold_script)
	seed.close_native_code()!

	mut revisit := VM.create()
	create_simple_execution_context(mut revisit)
	revisit.enable_native_code_cache_with_options(directory, '/usr/bin/false', options)!
	defer { revisit.close_native_code() or {} }
	mut warm_script := Script.parse(source, revisit.realm(), 'classic.js', unsafe { nil })!
	assert !revisit.can_prepare_native_script_templates(warm_script)
	revisit.diagnose_native_code(true)!
	revisit.run(mut warm_script)!
	make_later := revisit.global_object().get(mut revisit, PropertyName.from_str('makeLater'))!
	later := call(mut revisit, make_later, js_undefined(), [Value.from_i32(4)])!
	assert call(mut revisit, later, js_undefined(), [])!.as_i32() == 5
	assert call(mut revisit, later, js_undefined(), [])!.as_i32() == 9
	assert revisit.diagnose_native_code(false)!.entries == 4
	cache := revisit.native_code_cache_stats()
	assert cache.cache_hits == 3 && cache.cache_misses == 0
	assert cache.compiled_executables == 0 && cache.compiler_invocations == 0
}
