// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn function_cache_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'shared-functions.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })
}

fn test_sibling_closures_share_compilation_but_retain_separate_environments_and_register_arguments() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert function_cache_eval(mut vm, 'function factory(value){return function add(x){return value+x}}var first=factory(10),second=factory(20);first(1)===11&&second(2)===22&&first(3)===13&&second(4)===24')!.as_bool()
	a := vm.global_object().get(mut vm, PropertyName.from_str('first'))!.as_function()
	b := vm.global_object().get(mut vm, PropertyName.from_str('second'))!.as_function()
	if a is ECMAScriptFunction {
		if b is ECMAScriptFunction {
			body := a.executable
			assert body != unsafe { nil } && voidptr(body) == voidptr(b.executable)
			assert body.function_register_bindings.len == 1
			assert body.function_register_bindings[0].name == utf16_string('x')
			assert body.function_register_bindings[0].parameter_index == 0
		} else {
			assert false
		}
	} else {
		assert false
	}
	assert vm.realm().function_compilation_stats().reused > 0
}

fn test_shared_function_compilation_preserves_private_state_and_instance_specific_field_names() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert function_cache_eval(mut vm, 'function factory(value){return class Box{#value=value;read(){return this.#value}}}var A=factory(1),B=factory(2),a=new A,b=new B,denied=false;a.read();b.read();try{a.read.call(b)}catch(e){denied=e instanceof TypeError}a.read()===1&&b.read()===2&&denied')!.as_bool()
	assert function_cache_eval(mut vm, 'function make(key){return class{[key]=function(){return 1}}}var one=Symbol("one"),two=Symbol("two"),a=new (make(one)),b=new (make(two));a[one].name==="[one]"&&b[two].name==="[two]"&&a[one]()===1&&b[two]()===1')!.as_bool()
}

fn test_shared_frontend_syntax_keeps_compiled_constants_in_their_owning_realms() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	local := vm.realm()
	mut first := Script.parse('function factory(){return ()=>({})}var fn=factory();fn()', local, 'same.js', unsafe { nil })!
	a := vm.run(mut first)!
	create_simple_execution_context(mut vm)
	foreign := vm.realm()
	mut second := Script{ realm: foreign, filename: 'same.js', parsed: first.parsed, is_strict_mode: first.is_strict_mode }
	b := vm.run(mut second)!
	assert voidptr(a.as_object().internal_get_prototype_of()?) == voidptr(local.object_prototype_record())
	assert voidptr(b.as_object().internal_get_prototype_of()?) == voidptr(foreign.object_prototype_record())
	assert local.function_compilation_stats().entries > 0 && foreign.function_compilation_stats().entries > 0
}

fn compiled_named_cache_fixture(mut vm VM, source &Executable, name string) !&Executable {
	object := create_ecmascript_function(mut vm, source, 0, false, utf16_string(name), true)!
	value := Value.from_object(object)
	assert call(mut vm, value, js_undefined(), []Value{})!.as_i32() == 42
	function := value.as_function()
	if function is ECMAScriptFunction { return function.executable }
	return error('Missing compiled function')
}

fn test_function_cache_separates_names_and_defining_executables() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('() => 42;', vm.realm(), 'same.js', unsafe { nil })!
	source := script.compile(mut vm)!
	first := compiled_named_cache_fixture(mut vm, source, 'first')!
	key := voidptr(script.parsed.function_table.get(FunctionId{id: 0}))
	entry := vm.realm().function_executable_cache[key] or { panic('Missing compiled cache entry') }
	assert entry.alternate == unsafe { nil }
	second := compiled_named_cache_fixture(mut vm, source, 'second')!
	mut moved := &Script{realm: vm.realm(), filename: 'moved.js', starting_line: 9, parsed: script.parsed}
	moved_source := moved.compile(mut vm)!
	third := compiled_named_cache_fixture(mut vm, moved_source, 'first')!
	assert first.name.str() == 'first' && second.name.str() == 'second'
	assert first.starting_line == 1 && third.starting_line == 9
	assert voidptr(first) != voidptr(second) && voidptr(first) != voidptr(third)
	assert voidptr(compiled_named_cache_fixture(mut vm, source, 'first')!) == voidptr(first)
	assert voidptr(compiled_named_cache_fixture(mut vm, source, 'second')!) == voidptr(second)
	assert voidptr(compiled_named_cache_fixture(mut vm, moved_source, 'first')!) == voidptr(third)
	assert vm.realm().function_compilation_stats().entries == 3
}

fn test_parser_declarations_preserve_duplicate_and_nested_hoists() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	result := function_cache_eval(mut vm, '
		function plain({value} = {value: 2}) {
			if (value > 0) { let increment = 1; return value + increment; }
			return 0;
		}
		function hoisted({value} = {value: 10}) {
			var original = first() + second();
			function first() { return 1 }
			function second() { return value }
			labelled: function first() { return 7 }
			return original;
		}
		function nested(seed) {
			if (seed) { function branch(){ return value + seed } }
			for (var value of [4]) { var inside = 1 }
			return branch() + inside;
		}
		var dynamic = Function("return make(); function make(){return 20}");
		plain() === 3 && hoisted() === 17 && nested(5) === 10 && dynamic() === 20;
	')!
	assert result.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert (activity.function_var_walks_skipped > 0) == use_parser_function_declarations
	assert (activity.function_hoist_plans > 0) == use_parser_function_declarations
	assert (activity.function_hoist_walks_skipped > 0) == (use_parser_function_declarations
		&& use_complete_function_hoist_plan)
}

fn test_complete_hoist_plan_covers_empty_and_unique_plans_but_not_duplicates() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		function plain() { if (true) { let local = 5; return local; } }
		function unique() {
			var value = first() * second();
			labelled: function first() { return 3 }
			function second() { return 4 }
			return value;
		}
		function duplicate() {
			var value = earlier();
			function earlier() { return 1 }
			label: function earlier() { return 7 }
			return value;
		}
		plain() + unique() + duplicate();
	', vm.realm(), 'full-hoist-plan.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 24
	mut plans := map[string]bool{}
	for entry in script.parsed.function_table.entries {
		data := entry or { continue }
		name := data.name or { continue }
		scope := data.body.kind.scope() or { continue }
		metadata := scope.function_scope_data or { continue }
		plans[name.name_string()] = metadata.complete_function_hoist_plan
	}
	assert plans['plain'] && plans['unique']
	assert 'duplicate' in plans && !plans['duplicate']
}

fn test_function_lexical_plan_preserves_body_and_nested_bindings() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		"use strict";
		function blockOnly(n) { { let value = n; return value + 1; } }
		function constant(before) { if (before) return value; const value = 17; return value; }
		function classBinding(before) {
			if (before) return C;
			class C { static answer() { return 23; } }
			return C.answer();
		}
		function pattern() { let {value} = {value: 31}; return value; }
		let constantTDZ, classTDZ;
		try { constant(true); } catch (error) { constantTDZ = error instanceof ReferenceError; }
		try { classBinding(true); } catch (error) { classTDZ = error instanceof ReferenceError; }
		blockOnly(4) === 5 && constant(false) === 17 && classBinding(false) === 23 && pattern() === 31
			&& constantTDZ && classTDZ;
	', vm.realm(), 'function-lexicals.js', unsafe { nil })!
	assert vm.run(mut script)!.as_bool()
	mut plans := map[string]bool{}
	for entry in script.parsed.function_table.entries {
		data := entry or { continue }
		name := data.name or { continue }
		scope := data.body.kind.scope() or { continue }
		metadata := scope.function_scope_data or { continue }
		plans[name.name_string()] = metadata.has_body_lexical_declarations
	}
	assert 'blockOnly' in plans && !plans['blockOnly']
	assert plans['constant'] && plans['classBinding'] && plans['pattern']
	stats := vm.realm().function_compilation_stats()
	assert (stats.lexical_declaration_walks_skipped > 0) == (use_parser_function_declarations && use_parser_function_lexicals)
}
