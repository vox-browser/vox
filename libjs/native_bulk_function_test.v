module libjs

import os
import rand

fn test_bulk_function_plan_preserves_values_guards_budget_and_suspension() {
	if !native_bulk_functions_enabled || !use_native_word_literals() { return }
	native_bulk_functions_for_test = true
	defer { native_bulk_functions_for_test = false }
	tmp := os.getenv('TMPDIR')
	directory := os.join_path(if tmp == '' { os.temp_dir() } else { tmp }, 'vox-native-function-plan-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('function read(o, value, factor, flag) {
		try {
			var numeric = +value, n = (numeric * factor + 5) | 0;
			if (flag) n = (n >> 1) ^ 3;
			else n = n % 5;
			return [n, typeof value, "a" < "b", numeric == "4", o.length, o[0], o.x, o.y ?? "fallback"].join(":");
		} catch (error) { return error; }
	}
	function* take(o) { var n = (o.x + 1) * 2 - 26; if (n > 0) yield n; return o[0] * 3 - 6; }
	var array = [6]; array.x = 25;
	var iterator = take(array);
	[read(array,4,2,true), read(array,{valueOf(){return 4}},2,false),
	 read({get length(){throw 77}},4,2,false), iterator.next().value, iterator.next().value].join("|");',
		vm.realm(), 'bulk-function-plan.js', unsafe { nil })!
	mut tier := vm.native_tier or { panic('Missing native tier') }
	expected := vm.run(mut script)!.as_string().utf16_string().str()
	assert expected == '5:number:true:true:1:6:25:fallback|3:object:true:true:1:6:25:fallback|77|26|12'
	selected := tier.observed
	assert selected.any(it.instructions.len >= native_bulk_function_minimum
		&& it.instructions.any(it.op == .generator_start))
	source, fast_count := native_source(selected, true)!
	assert source.contains('return run_bulk_function(state,v,budget,limited,pc,slow,fast_steps,argc,')
	assert fast_count > 20
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	for index, executable in selected { tier.set_native_entry(executable, compiled.entries[index]) }
	mut modes := [][]string{}
	for enabled in [false, true] {
		vm.use_native_code(enabled)!
		vm.diagnose_native_code(true)!
		assert vm.run(mut script)!.as_string().utf16_string().str() == expected
		mut observed := []string{}
		for budget in 1 .. 225 {
			if value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(budget)}) {
				observed << value.str()
			} else {
				assert is_throw_completion(err)
				observed << (thrown_value(err).as_object().error_message() or { '' })
			}
			assert vm.interpreter_stack().native_depth == 0 && !vm.instruction_budget_active
		}
		activity := vm.diagnose_native_code(false)!
		assert (activity.fast_steps > 20 && activity.specialized_property_steps > 0) == enabled
		assert (activity.native_length_steps > 0 && activity.native_index_steps > 0) == enabled
		modes << observed
	}
	assert modes[0] == modes[1]
}
