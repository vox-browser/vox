module libjs

import os
import rand

fn register_eval(source string) !Value {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'registers.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })
}

fn test_register_bindings_preserve_reads_writes_missing_arguments_and_shadowing() {
	for enabled in [false, true] {
		set_register_bindings_for_testing(enabled)
		for source in [
			'function f(a,b){var c=a+1; a=c; b=2; return a*b}f(20)',
			'function f(a){var a=42;return a}f(1)',
			'function f(a){return a+(a=21)}f(21)',
			'function f(a,b){return b(a,a=0)}f(42,function(x,y){return x})',
			'function f(a){var b=42;try{throw 1}catch(b){b=0}return b}f(0)',
			'function f(a){var b;({x:b}={x:42});return b}f(0)',
			'function f(a){var b;for(b of [42]){}return b}f(0)',
			'function f(a){a+=1;return a++ + --a}f(20)',
			'function f(a){var x;return typeof x=="undefined" && typeof a=="undefined"?42:0}f()',
			'function f(a){ {let a=0;a=1}return a}f(42)',
			'function f(a){try{throw 0}catch(a){a=1}return a}f(42)',
			'function f(a){var x=0;for(var i=0;i<6;i++){x+=7}return x}f(1)',
			'function f(a){[a]=[42];return a}f(0)',
			'function f(a){({x:a}={x:42});return a}f(0)',
			'function f(a){for(a of [42]){}return a}f(0)',
			'function f(a){for(var a in {42:1}){}return +a}f(0)',
			'function f(a){return delete a ? 0 : 42}f(0)',
			'function f(a){return a(21)}f(function(x){"use strict";return this===undefined?x*2:0})',
		] {
			assert register_eval(source)!.as_double() == 42, source
		}
	}
	set_register_bindings_for_testing(true)
}

fn test_register_bindings_keep_captures_arguments_eval_and_complex_parameters() {
	for source in [
		'function f(a){var b=1;return ()=>a+b}f(41)()',
		'function f(a,b){b=1;return ()=>a+b}f(41,0)()',
		'function f(a){arguments[0]=42;return a}f(0)',
		'function f(a){return ()=>arguments[0]}f(42)()',
		'function f(a,a){return a}f(0,42)',
		'function f(a=42){return a}f()',
		'function f({a}){return a}f({a:42})',
		'function f(a){function a(){return 42}return a()}f(0)',
		'const limit=3; function f(a,b,c,d){const keep=()=>b;d+=limit;return a+c+d+keep()}f(6,10,12,11)',
	] {
		assert register_eval(source)!.as_double() == 42, source
	}
}

fn test_parameter_register_lookup_preserves_sparse_positions_and_names() {
	first := utf16_string('first')
	third := utf16_string('third')
	variable := utf16_string('variable')
	generator := BytecodeGenerator{
		executable: &Executable{}
		register_bindings: [
			FunctionRegisterBinding{name: first, local_type: 1, local_index: 0},
			FunctionRegisterBinding{name: third, local_type: 1, local_index: 2},
			FunctionRegisterBinding{name: variable, local_type: 2, local_index: 1},
		]
		variable_positions: [-1, 2]
	}
	assert generator.identifier_register_position(&Identifier{name: &first, local_type: 1})? == 0
	assert generator.identifier_register_position(&Identifier{name: &third, local_type: 1, local_index: 2})? == 1
	assert generator.identifier_register_position(&Identifier{name: &variable, local_type: 2, local_index: 1})? == 2
	assert generator.identifier_register_position(&Identifier{name: &first, local_type: 1, local_index: 1}) == none
	assert generator.identifier_register_position(&Identifier{name: &first, local_type: 1, local_index: 2}) == none
	assert generator.identifier_register_position(&Identifier{name: &first}) == none
	assert generator.identifier_register_position(&Identifier{name: &first, local_type: 1, is_inside_scope_with_eval: true}) == none
}

fn test_register_bindings_emit_native_eligible_local_moves() {
	set_register_bindings_for_testing(true)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function f(a){var b=a+1;return b}f(41)', vm.realm(), 'registers.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 42
	global := script.realm.global_object or { panic('Missing global') }
	value := global.internal_get(mut vm, PropertyName.from_str('f'), Value.from_object(global))!
	mut callable := value.as_object().callable() or { panic('Missing function') }
	if mut callable is ECMAScriptFunction {
		executable := callable.executable
		assert executable != unsafe { nil }
		assert executable.function_register_bindings.len == 2
		assert executable.local_variable_names.len == 2
		assert !executable.instructions.any(it.op in [.get_binding, .set_binding, .set_variable])
	} else {
		assert false
	}
}

fn test_function_var_name_index_compares_the_original_declarations() {
	alpha := utf16_string('α')
	other := utf16_string('β')
	function_name := utf16_string('nested')
	declarations := [VarToInit{name: alpha}, VarToInit{name: other},
		VarToInit{name: function_name, is_function_name: true}]
	mut indexed := function_var_name_index(declarations)
	assert is_function_var_name(declarations, indexed, &alpha)
	assert !is_function_var_name(declarations, indexed, &function_name)
	// Model two distinct names resolving to the same index key.
	indexed.set(utf16_lookup_hash(alpha), 1)
	assert is_function_var_name(declarations, indexed, &alpha)
	indexed.set(utf16_lookup_hash(function_name), 1)
	assert !is_function_var_name(declarations, indexed, &function_name)
}

fn test_large_function_var_plan_preserves_slot_order_and_shadowing() {
	mut source := 'function f(input){var α=input;'
	for index in 0 .. 24 { source += 'var slot${index}=${index};' }
	source += 'var α;function hoisted(){return 2}{let α=100;α++}' +
		'try{throw 1}catch(slot0){slot0++}return α+slot0+slot23+hoisted()}f(17)'
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'large-var-plan.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 42
	function := global_function_for_test(mut vm, script, 'f')
	bindings := function.executable.function_register_bindings.map(it.name.str())
	assert bindings.len == 26 && bindings[0] == 'input'
	assert bindings.contains('α') && bindings.contains('slot0') && bindings.contains('slot23')
	assert !bindings.contains('hoisted')
}

fn test_register_bindings_native_cache_revisit_preserves_values_and_frame_cleanup() {
	directory := os.join_path(os.temp_dir(), 'vox-register-bindings-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 {
			'/usr/bin/clang'
		} else {
			'/usr/bin/false'
		})!
		vm.diagnose_native_code(true)!
		mut script := Script.parse('function sum(n){var a=0;while(n>0){a+=n;n--}return a}sum(6)', vm.realm(), 'register-native.js', unsafe { nil })!
		assert vm.run(mut script)!.as_double() == 21
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		if visit == 1 {
			assert stats.compiler_invocations == 0 && stats.cache_misses == 0 && stats.cache_hits == 2
			assert activity.entries > 0 && activity.fast_steps > 0
		}
		assert vm.interpreter_stack().depth() == 0 && vm.execution_context_stack().len == 1
		vm.close_native_code()!
	}
}

fn test_register_bindings_preserve_loop_budget_boundaries_and_cleanup() {
	defer { set_register_bindings_for_testing(true) }
	for budget in 1 .. 100 {
		mut completed := []bool{}
		for enabled in [false, true] {
			set_register_bindings_for_testing(enabled)
			mut vm := VM.create()
			create_simple_execution_context(mut vm)
			mut script := Script.parse('function sum(n){var a=0;while(n>0){a+=n;n--}return a}sum(6)', vm.realm(), 'register-budget.js', unsafe { nil })!
			if value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: u64(budget) }) {
				assert value.as_double() == 21
				completed << true
			} else {
				assert is_throw_completion(err)
				assert thrown_value(err).as_object().error_message()?.contains('budget')
				completed << false
			}
			assert vm.interpreter_stack().depth() == 0 && vm.execution_context_stack().len == 1
			assert !vm.instruction_budget_active
		}
		// Register reads skip the environment path's copies, so they never need
		// a larger budget than the same loop through environment bindings.
		assert completed[1] || !completed[0], 'Budget ${budget}'
	}
}

fn global_function_for_test(mut vm VM, script &Script, name string) &ECMAScriptFunction {
	global := script.realm.global_object or { panic('Missing global') }
	value := global.internal_get(mut vm, PropertyName.from_str(name), Value.from_object(global)) or { panic(err) }
	callable := value.as_object().callable() or { panic('Missing function') }
	if callable is ECMAScriptFunction { return callable }
	panic('Not an ECMAScript function')
}

fn test_register_bindings_use_parser_duplicate_parameter_information() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(r'
		function distinct(a, b, c, d) { "use strict"; return a + b + c + d; }
		function duplicate(a, b, \u0061) { return a + b; }
		var dynamic = Function("a", "a", "return a;");
		distinct(1, 2, 3, 4) + duplicate(1, 10, 20) + dynamic(0, 2);
	', vm.realm(), 'register-parameters.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 42
	distinct := global_function_for_test(mut vm, script, 'distinct')
	assert distinct.executable.function_register_bindings.map(it.name.str()) == ['a', 'b', 'c', 'd']
	for name in ['duplicate', 'dynamic'] {
		function := global_function_for_test(mut vm, script, name)
		assert function.executable.function_register_bindings.len == 0
	}
}

fn test_register_bindings_cover_arrows_and_functions_with_nested_declarations() {
	defer { set_register_bindings_legacy_scope_for_testing(false) }
	for legacy in [true, false] {
		set_register_bindings_legacy_scope_for_testing(legacy)
		for source in [
			'var f=(a)=>{var b=a+1;return b*2};f(20)',
			'function f(a){function g(x){return x+1}var b=g(a);return b}f(41)',
			'function f(a){var g=function(){return a};function h(){return 1}return g()+h()}f(41)',
			'function f(a){function a(){return 42}return a()}f(0)',
			'function f(){var b=1;function b(){return 0}return b}f()+41',
			'function f(n){var s=0;var add=(x)=>x;for(var i=0;i<n;i++)s+=add(i);return s}f(9)+6',
			'(a=>{var b=a;return ()=>b})(42)()',
			'function f(a){if(a){function g(){return 42}}return g()}f(1)',
			'function f(a){var g=a;{function g(){return 0}}return typeof g=="function"?42:0}f(1)',
		] {
			assert register_eval(source)!.as_double() == 42, source
		}
	}
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var f=(a)=>{var b=a+1;return b};function g(a){function h(){return 1}var c=a+h();return c}f(41)+g(41)',
		vm.realm(), 'registers.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 84
	arrow := global_function_for_test(mut vm, script, 'f')
	arrow_code := arrow.executable
	assert arrow_code != unsafe { nil }
	assert arrow_code.function_register_bindings.len == 2
	assert !arrow_code.instructions.any(it.op in [.get_binding, .set_binding, .set_variable])
	// The nested declaration h stays in the environment; a and c are registers.
	outer := global_function_for_test(mut vm, script, 'g')
	outer_code := outer.executable
	assert outer_code != unsafe { nil }
	assert outer_code.function_register_bindings.map(it.name.str()) == ['a', 'c']
}
