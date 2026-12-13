// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn parameters_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'parameters.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 10000}) or {
		if is_throw_completion(err) { return error(thrown_value(err).as_object().error_message() or { thrown_value(err).str() }) }
		return err
	}
}

fn test_default_parameters_initialize_left_to_right_and_only_for_undefined() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert parameters_eval(mut vm, 'var order="";function f(a=(order+="a",40),b=(order+="b",a+2)){return b};f()===42&&order==="ab"&&f(1,null)===null&&f(1,false)===false&&f(1,0)===0')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a,b=2,c){return a+b};f.length===1&&f(40)===42')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a,b=(a=42)){return a};f(1)===42')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=function(){},b=()=>1){return a.name+":"+b.name};f()==="a:b"')!.as_bool()
	assert parameters_eval(mut vm, 'function Box(a=42){this.value=a};new Box().value===42')!.as_bool()
}

fn test_default_parameter_tdz_and_body_environment_separation() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for declaration in ['function f(a=a){}', 'function f(a=b,b=1){}', 'function f(a=typeof b,b=1){}', 'function f(a=inside){var inside=42}', 'function f(a=inside()){function inside(){return 42}}'] {
		assert parameters_eval(mut vm, declaration+';var caught=false;try{f()}catch(e){caught=e instanceof ReferenceError};caught')!.as_bool()
	}
	assert parameters_eval(mut vm, 'function f(a=1,b=()=>a){var a;a=42;return b()};f()===1')!.as_bool()
	assert parameters_eval(mut vm, 'var outside=42;function f(a=()=>outside){var outside=1;return a()};f()===42')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=1,b=()=>a){var a;return a===1&&b()===1};f()')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=1){try{throw 2}catch(e){return a+e}};f(40)===42')!.as_bool()
}

fn test_body_entry_keeps_the_parameter_environment_if_copying_a_binding_throws() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut parameters := FunctionEnvironment.create(none)
	name := utf16_string('stillPending')
	parameters.create_mutable_binding(mut vm, name, false)!
	mut frame := ExecutionContext.create(reserved_register_count, []Value{}, 0)
	frame.lexical_environment = Environment(parameters)
	frame.variable_environment = Environment(parameters)
	executable := &Executable{global_bindings: [GlobalBinding{name: name}]}
	for use_slot in [false, true] {
		if _ := enter_function_body(mut vm, mut frame, executable, use_slot) {
			assert false, 'An uninitialized parameter cannot enter the function body'
		} else {
			assert is_throw_completion(err)
			assert thrown_value(err).as_object().error_message()?.contains('stillPending')
		}
		assert environment_identity(frame.lexical_environment?) == voidptr(parameters)
		assert environment_identity(frame.variable_environment?) == voidptr(parameters)
	}
}

fn test_body_entry_preserves_initialized_slots_and_the_outer_parameter_values() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut parameters := FunctionEnvironment.create(none)
	copied := utf16_string('copied')
	absent := utf16_string('absent')
	parameters.create_mutable_binding(mut vm, copied, false)!
	parameters.initialize_binding(mut vm, copied, Value.from_i32(42), .normal)!
	mut frame := ExecutionContext.create(reserved_register_count, []Value{}, 0)
	frame.lexical_environment = Environment(parameters)
	executable := &Executable{global_bindings: [GlobalBinding{name: copied}, GlobalBinding{name: absent}]}
	enter_function_body(mut vm, mut frame, executable, true)!
	mut body := native_declarative_binding_environment(frame.lexical_environment?)
	assert body != unsafe { nil }
	assert environment_identity(frame.variable_environment?) == voidptr(body)
	assert environment_identity(body.outer?) == voidptr(parameters)
	assert body.serial_number == 2
	assert body.bindings.len == 2 && body.bindings[0].name == copied && body.bindings[1].name == absent
	for binding in body.bindings {
		assert binding.initialized && binding.mutable_ && !binding.can_be_deleted && !binding.strict
	}
	assert body.get_binding_value(mut vm, copied, false)!.as_i32() == 42
	assert body.get_binding_value(mut vm, absent, false)!.is_undefined()
	body.set_mutable_binding(mut vm, copied, Value.from_i32(7), false)!
	assert parameters.get_binding_value(mut vm, copied, false)!.as_i32() == 42
}

fn test_rest_parameters_make_fresh_arrays_without_mapping_arguments() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert parameters_eval(mut vm, 'function f(a,...rest){rest[0]=40;arguments[0]=99;return a===1&&rest.length===2&&Array.isArray(rest)&&rest[0]+rest[1]===42&&arguments.length===3};f(1,2,2)&&f.length===1')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a,...rest){return rest};f().length===0&&f(1)!==f(1)')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=1){var caught=false;try{arguments.callee}catch(e){caught=e instanceof TypeError};arguments[0]=2;return caught&&a===1};f(1)')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=arguments){var arguments;return a===arguments};f()')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=()=>arguments){var arguments=42;return typeof a()==="object"&&arguments===42};f()')!.as_bool()
}

fn test_rest_argument_copy_preserves_frame_bounds_and_budget() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut frame := ExecutionContext.create(reserved_register_count, []Value{}, 3)
	frame.passed_argument_count = 3
	frame.set_argument(1, Value.from_i32(41))
	frame.set_argument(2, Value.from_i32(42))
	vm.instruction_budget_active = true
	vm.instruction_budget = 2
	mut rest := vm.create_rest_arguments(frame, 1)!.object
	assert vm.instruction_budget == 0
	assert rest.array_object?.length == 2
	frame.set_argument(1, Value.from_i32(99))
	assert rest.get(mut vm, PropertyName.from_number(0))!.as_i32() == 41
	assert rest.get(mut vm, PropertyName.from_number(1))!.as_i32() == 42

	vm.instruction_budget = 1
	if _ := vm.create_rest_arguments(frame, 1) {
		assert false, 'The second argument must exhaust the budget'
	} else {
		assert is_throw_completion(err)
		assert thrown_value(err).as_object().error_message()? == 'LibJS instruction budget exceeded'
		assert vm.instruction_budget == 0
	}

	// Embedding-created frames can report passed arguments beyond their
	// reserved slots. They still produce explicit undefined elements.
	frame.passed_argument_count = 4
	vm.instruction_budget_active = false
	extended := vm.create_rest_arguments(frame, 1)!
	assert extended.length == 3 && extended.object.has_own_property(PropertyName.from_number(2))
	mut object := extended.object
	assert object.get(mut vm, PropertyName.from_number(2))!.is_undefined()
	assert vm.create_rest_arguments(frame, 4)!.length == 0
}

fn test_parameter_patterns_defaults_rest_and_iterator_closing() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert parameters_eval(mut vm, 'function f({a:x=40,n:{b=2},...rest}={n:{}}){return x+b+(rest.extra||0)};f()===42&&f({a:20,n:{b:20},extra:2})===42')!.as_bool()
	assert parameters_eval(mut vm, 'function f([a=40,,...rest]){return a+rest[0]};f([undefined,1,2])===42')!.as_bool()
	assert parameters_eval(mut vm, 'var closed=0,o={};o[Symbol.iterator]=function(){return {next:function(){return {value:42,done:false}},return:function(){closed++;return {}}}};function f([a]){return a};f(o)===42&&closed===1')!.as_bool()
	assert parameters_eval(mut vm, 'var closed=0,o={};o[Symbol.iterator]=function(){return {next:function(){return {value:undefined,done:false}},return:function(){closed++;return {}}}};function fail(){throw 42};function f([a=fail()]){};var caught=false;try{f(o)}catch(e){caught=e===42};caught&&closed===1')!.as_bool()
}

fn test_arrow_parameter_expressions_keep_lexical_arguments_and_this() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert parameters_eval(mut vm, 'function f(a){return ((b=arguments[0])=>b)()};f(42)===42')!.as_bool()
	assert parameters_eval(mut vm, 'var o={value:42,f:function(){return ((a=this.value)=>a)()}};o.f()===42')!.as_bool()
	assert parameters_eval(mut vm, 'function f({arguments}){return arguments};f({arguments:42})===42')!.as_bool()
	assert parameters_eval(mut vm, 'function f(a=arguments[0]){function arguments(){return 42};return arguments()};f()===42')!.as_bool()
}

fn test_non_simple_parameters_reuse_native_code_in_a_fresh_vm() {
	directory := os.join_path(os.temp_dir(), 'vox-parameters-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' })!
		vm.diagnose_native_code(true)!
		assert parameters_eval(mut vm, 'function f({a=1}={},...rest){var a;var missing;if(missing!==undefined)throw 0;return a+rest[0]};f(undefined,41)')!.as_double() == 42
		activity := vm.diagnose_native_code(false)!
		expected_spans := if borrow_rest_argument_spans && use_fresh_array_storage() { u64(1) } else { u64(0) }
		assert activity.rest_argument_spans == expected_spans
		assert activity.rest_argument_span_values == expected_spans
		stats := vm.flush_native_code_cache()!
		handler := unsafe { InlineHandler(inline_handlers_by_opcode[int(OpCode.enter_function_body)]) }
		if visit == 0 {
			assert activity.interpreted_function_body_entries == if handler == .function_body_entry { u64(1) } else { u64(0) }
		} else {
			assert stats.cache_hits == 2 && stats.cache_misses == 0 && stats.compiler_invocations == 0 && activity.entries >= 2
			assert activity.native_function_body_entries == if direct_function_body_entry && !checked_interpreter_operands { u64(1) } else { u64(0) }
		}
		expected_fused := if fuse_function_body_bindings {
			2 * (activity.interpreted_function_body_entries + activity.native_function_body_entries)
		} else { u64(0) }
		assert activity.fused_function_body_bindings == expected_fused
		assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
		vm.close_native_code()!
	}
}
