module libjs

import os
import rand

fn call_plan_eval(source string) !Value {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'call-plan.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })
}

fn test_empty_parameter_plan_keeps_passed_arguments() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		function unbound() { return arguments[0] }
		unbound(42) === 42 && unbound() === undefined && unbound(false, 42) === false;
	', vm.realm(), 'short-call-plan.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 200000})!.as_bool()
	activity := vm.diagnose_native_code(false)!
	expected := if skip_empty_parameter_initialization && use_simple_parameter_plan && use_register_call_metadata()
		&& use_direct_call_bindings() { u64(3) } else { u64(0) }
	assert activity.empty_parameter_initializations_skipped == expected
}

fn test_call_plan_retains_arguments_decisions_across_syntax_release() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	parsed := parse_source_releasable('
		function pure(a) { return a }
		function observed(a) { arguments[0] = 40; return a }
		function shadow(arguments) { return arguments }
		pure(2) + observed(1) + shadow(0);
	' + '/*' + 'x'.repeat(syntax_arena_minimum_bytes) + '*/', .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'arguments-plan.js', parsed: parsed}
	assert vm.run(mut script)!.as_double() == 42
	activity := vm.diagnose_native_code(true)!
	expected := u64(if cache_arguments_binding && use_simple_parameter_plan { 3 } else { 0 })
	assert activity.arguments_binding_plan_hits == expected
	mut probe := Script.parse('pure(2) + observed(1) + shadow(0)', vm.realm(), 'arguments-plan-probe.js', unsafe { nil })!
	parsed.release_syntax()
	assert vm.run(mut probe)!.as_double() == 42
	if parsed.syntax_is_released() {
		released := vm.diagnose_native_code(true)!
		assert released.arguments_binding_plan_hits == 0
		parsed.ensure_syntax()!
		assert vm.run(mut probe)!.as_double() == 42
		assert vm.diagnose_native_code(false)!.arguments_binding_plan_hits == expected
	}
}

// Register parameters, environment parameters and vars, captured vars and
// closures sharing one compiled body keep their FunctionDeclarationInstantiation values.
fn test_call_plan_preserves_parameters_and_var_bindings() {
	for enabled in [false, true] {
		set_register_call_metadata_for_testing(enabled)
		for source, expected in {
			'function f(a,a){return a === undefined && arguments[0] === 42 ? 42 : 0}f(42)': 42.0
			'function f(a,b){return (()=>b)()+a}f(40,2,99)': 42.0
			'function f(a,b,eval){return eval(a,b)}f(40,2,(a,b)=>a+b)': 42.0
			'function f(a,b){var c=1,d=2,e=3,g=4,h=5,i=6,j=7,k=8;return a+b+c+d+e+g+h+i+j+k}f(1,2)+f(3,4)':                 82.0
			'function f(a,b){var c=1,d=2,e=3,g=4,h=5,i=6,j=7,k=8,m;return typeof m=="undefined"&&b===undefined?a:0}f(42)': 42.0
			'function f(a){var a;return a}f(42)':                                                                       42.0
			'function f(a,b){var a,b,c,d,e,g,h,i,j;return a+b}f(40,2)':                                                 42.0
			'function f(a){var x=1,y=2,z=3,w=4,v=5,u=6,t=7,s=8,r=9;var g=function(){return a+x};return g()}f(41)':     42.0
			'function f(a){var x=1,y=2,z=3,w=4,v=5,u=6,t=7,s=8,captured=34;function g(){return captured+x+y+z}return g()+a-a}f(0)': 40.0
			'function mk(n){return function(a){var b=1,c=2,d=3,e=4,g=5,h=6,i=7,j=8;return a+n+b+c+d+e+g+h+i+j}}mk(1)(1)+mk(2)(2)': 78.0
			'function f(a,a){var b=1,c=2,d=3,e=4,g=5,h=6,i=7,j=8;return a}f(1,42)':                                    42.0
			'function f(a,b=a){var c=1,d=2,e=3,g=4,h=5,i=6,j=7,k=8;return a+b}f(21)':                                  42.0
			'function f(){var n=0;for(var i=0;i<20;i++){n+=g(i)}return n}function g(a){var b=a,c,d,e,h,i2,j,k,l;return b}f()': 190.0
		} {
			actual := call_plan_eval(source) or { panic('${enabled}: ${source}: ${err}') }
			assert actual.is_number(), source
			assert actual.as_double() == expected, '${enabled}: ${source}: ${actual.as_double()}'
		}
	}
	set_register_call_metadata_for_testing(true)
}

// The plan belongs to the compiled body and its register metadata.
fn test_call_plan_is_shared_by_closures_and_rebuilt_for_new_metadata() {
	set_register_call_metadata_for_testing(true)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function mk(n){return function(a){var b=1,c=2,d=3,e=4,g=5,h=6,i=7,j=8;return a+n+b+c+d+e+g+h+i+j}}var p=mk(1),q=mk(2);p(1)+q(2)',
		vm.realm(), 'call-plan-shared.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 78
	global := script.realm.global_object or { panic('Missing global') }
	mut functions := []&ECMAScriptFunction{}
	for name in ['p', 'q'] {
		value := global.internal_get(mut vm, PropertyName.from_str(name), Value.from_object(global))!
		callable := value.as_object().callable() or { panic('Missing function') }
		if callable is ECMAScriptFunction { functions << callable } else { assert false }
	}
	first := functions[0].executable
	assert first != unsafe { nil }
	second := functions[1].executable
	assert second != unsafe { nil }
	assert voidptr(first) == voidptr(second)
	plan := first.call_plan or { panic('Missing call plan') }
	assert plan.parameter_slots.len == 1 && plan.parameter_slots[0] >= 0
	assert plan.environment_vars.len == 0
	assert voidptr(functions[0].call_plan(mut vm, first)) == voidptr(plan)
	// Replacement register metadata (a reloaded body) gets its own plan.
	changed := &Executable{
		...*second
		function_register_bindings: second.function_register_bindings.clone()
	}
	rebuilt := functions[1].call_plan(mut vm, changed)
	assert voidptr(rebuilt) != voidptr(plan) && rebuilt.parameter_slots == plan.parameter_slots
	assert voidptr(first.call_plan?) == voidptr(plan)
}

fn test_complex_call_plan_keeps_nested_names_in_parameter_order() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		function make(n) {
			return function (read = () => a, { x: [a, b = 2] } = { x: [n] }, ...tail) {
				var n = 0;
				return read() + b + tail.length + n;
			}
		}
		var f = make(40), g = make(38);
		f() + g(undefined, undefined, 0, 1);
	', vm.realm(), 'complex-call-plan.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 84
	global := vm.global_object()
	value := global.internal_get(mut vm, PropertyName.from_str('f'), Value.from_object(global))!
	callable := value.as_object().callable() or { panic('Missing function') }
	assert callable is ECMAScriptFunction
	plan := (callable as ECMAScriptFunction).executable.call_plan?
	assert !plan.simple_parameters
	assert plan.parameter_names.map(it.str()) == if keep_call_binding_allocations {
		[]string{}
	} else {
		['read', 'a', 'b', 'tail']
	}
}

fn test_simple_call_plan_indexes_duplicates_and_keeps_missing_register_values() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('
		function packed(a,b,c){return a+b+(c===undefined?0:c)}
		function single(a){return a===undefined ? 9 : a}
		function mapped(a,a,b){arguments[1]=40;return arguments[0]===7?a+b:0}
		packed(40,2,99)+packed(40,2)+mapped(7,1,2)+single(5,88)+single()
	', vm.realm(), 'simple-call-plan-layout.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 239
	if !use_simple_parameter_plan || look_up_call_parameters { return }
	packed := vm.global_object().get(mut vm, PropertyName.from_str('packed'))!.as_function() as ECMAScriptFunction
	single := vm.global_object().get(mut vm, PropertyName.from_str('single'))!.as_function() as ECMAScriptFunction
	mapped := vm.global_object().get(mut vm, PropertyName.from_str('mapped'))!.as_function() as ECMAScriptFunction
	packed_plan := packed.executable.call_plan?
	single_plan := single.executable.call_plan?
	mapped_plan := mapped.executable.call_plan?
	assert packed_plan.first_dense_parameter_slot >= 0
	assert packed_plan.parameter_slots.len == 3
	assert packed_plan.simple_bindings.len == if compact_dense_parameter_plans { 0 } else { 3 }
	assert single_plan.parameter_slots.len == 1
	assert (single_plan.first_dense_parameter_slot >= 0) == compact_dense_parameter_plans
	assert single_plan.simple_bindings.len == if compact_dense_parameter_plans { 0 } else { 1 }
	assert mapped_plan.first_dense_parameter_slot < 0
	assert mapped_plan.simple_bindings.map(it.environment_index) == [0, 0, 1]
	activity := vm.diagnose_native_code(false)!
	assert activity.compact_dense_parameter_plans == if compact_dense_parameter_plans { u64(2) } else { u64(0) }
}

fn test_fused_call_parameter_bindings_keep_flags_order_and_serials() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut environment := FunctionEnvironment.create(none)
	a := utf16_string('a')
	b := utf16_string('b')
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	environment.initialize_call_parameter_at(mut vm, a, Value.from_i32(42), 0)!
	environment.initialize_call_parameter_at(mut vm, a, js_undefined(), 0)!
	environment.initialize_call_parameter_at(mut vm, b, Value.from_i32(7), 1)!
	activity := vm.diagnose_native_code(false)!
	assert activity.fused_call_parameter_bindings == if fuse_call_parameter_initialization { u64(2) } else { u64(0) }
	assert environment.binding_names() == [a, b]
	assert environment.serial_number == 2
	assert environment.bindings[0].value.is_undefined()
	assert environment.bindings[1].value.as_i32() == 7
	for binding in environment.bindings {
		assert binding.mutable_ && binding.initialized && !binding.strict && !binding.can_be_deleted
	}
}

fn test_compiled_fused_call_parameters_keep_captures_and_mapped_arguments() {
	directory := os.join_path(os.temp_dir(), 'vox-fused-parameters-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := '
		function dense(a,b){return b===undefined?a:a+b}
		function capture(a,a,b){return ()=>b===undefined ? String(a) : a+b}
		function mapped(a,a,b){arguments[1]=40;return ()=>a+b}
		var retained=capture(1,40,2), missing=capture(42), aliases=mapped(7,1,2);
		retained()===42 && missing()==="undefined" && aliases()===42 && retained()===42 && dense(40,2,33)===42 && dense(42)===42;
	'
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut script := Script.parse(source, vm.realm(), 'fused-parameters.js', unsafe { nil })!
		assert vm.run(mut script)!.to_boolean()
		stats := vm.compile_native_code(directory, if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, 1)!
		assert stats.cache_hit == (visit != 0)
		vm.diagnose_native_code(true)!
		assert vm.run(mut script)!.to_boolean()
		activity := vm.diagnose_native_code(false)!
		assert activity.entries >= 3
		assert (activity.fused_call_parameter_bindings > 0) == fuse_call_parameter_initialization
		vm.close_native_code()!
	}
}

fn test_simple_call_var_layout_keeps_parameters_and_implicit_arguments() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		function captured(a){var a,x=2,arguments;return (()=>a+x+arguments[0])()}
		function explicit(arguments){var arguments,x=2;return (()=>arguments+x)()}
		captured(20)+explicit(40)
	', vm.realm(), 'simple-call-var-layout.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 84
	if !use_simple_parameter_plan || look_up_call_vars { return }
	function := vm.global_object().get(mut vm, PropertyName.from_str('captured'))!.as_function() as ECMAScriptFunction
	plan := function.executable.call_plan?
	assert plan.environment_vars.map(it.str()) == ['a', 'x', 'arguments']
	assert plan.new_environment_var_mask == 0b110
	assert plan.arguments_var_mask == 0b100
}

fn test_simple_call_var_layout_handles_the_last_bit_and_wide_fallback() {
	for count in [64, 65] {
		mut names := []string{}
		mut declarations := []string{}
		for i in 1 .. count + 1 {
			name := 'v${i}'
			names << name
			declarations << '${name}=${i}'
		}
		source := 'function f(){var ${declarations.join(',')};return (()=>${names.join('+')})()}f()'
		assert call_plan_eval(source)!.as_double() == f64(count * (count + 1) / 2)
	}
}
