module libjs

import os
import rand

fn test_compiled_strict_assignment_to_captured_bindings() {
	cache := os.join_path(os.temp_dir(), 'vox-fixed-bindings-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse(r'
		function makeFixedAssignment() {
			"use strict";
			let count = 2;
			const fixed = 13;
			return function checkAssignments() {
				count = 2;
				const sum = count += (count = 100, 40);
				let readonly = false, tdz = false;
				try { fixed = (count += 1, 9); } catch (error) { readonly = error instanceof TypeError; }
				try { (function () { later += 1; })(); } catch (error) { tdz = error instanceof ReferenceError; }
				let later = 5;
				count ??= (count = 0);
				return sum === 42 && count === 43 && fixed === 13 && readonly && tdz && later === 5;
			};
		}
		var checkFixedAssignment = makeFixedAssignment();
		if (!checkFixedAssignment()) throw 0;
		checkFixedAssignment;
	', vm.realm(), 'fixed-binding-assignments.js', unsafe { nil })!
	value := vm.run(mut script)!
	callable := value.as_object().callable() or { panic('Missing assignment function') }
	assert callable is ECMAScriptFunction
	executable := (callable as ECMAScriptFunction).executable
	assert executable.instructions.any(it.op == .get_binding_reference) == !omit_fixed_assignment_references
	assert executable.instructions.any(it.op == .put_binding_reference) == !omit_fixed_assignment_references
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	assert call(mut vm, value, js_undefined(), [])!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries > 0
	assert activity.generic_fallbacks.any(it.opcode == 'get_binding_reference') == (!omit_fixed_assignment_references
		&& (!direct_binding_reference_dispatch || checked_interpreter_operands))
}

fn test_fixed_module_binding_remains_selected_across_yield() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut module_record := SourceTextModule.parse(r'
		var moduleCount = 2;
		function* update() { return moduleCount += (yield 1); }
		const iterator = update();
		if (iterator.next().value !== 1) throw 0;
		moduleCount = 100;
		const done = iterator.next(40);
		export const passed = done.done && done.value === 42 && moduleCount === 42;
	', vm.realm(), 'fixed-module-binding.js', unsafe { nil })!
	module_record.link(mut vm)!
	assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
	assert module_record.local_export_value(mut vm, 'passed')!.as_bool()
}

fn test_compiled_strict_assignment_to_captured_function_var() {
	cache := os.join_path(os.temp_dir(), 'vox-fixed-function-var-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse(r'
		function makeUpdate() {
			"use strict";
			var selected = 2;
			return function update(value) {
				selected = 2;
				const result = selected += (selected = 100, value);
				return result === 42 && selected === 42;
			};
		}
		const updateSelected = makeUpdate();
		if (!updateSelected(40)) throw 0;
		updateSelected;
	', vm.realm(), 'fixed-function-var.js', unsafe { nil })!
	value := vm.run(mut script)!
	callable := value.as_object().callable() or { panic('Missing assignment function') }
	assert callable is ECMAScriptFunction
	executable := (callable as ECMAScriptFunction).executable
	skip_reference := omit_fixed_assignment_references && omit_fixed_function_var_references
	assert executable.instructions.any(it.op == .get_binding_reference) == !skip_reference
	assert executable.instructions.any(it.op == .put_binding_reference) == !skip_reference
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	assert call(mut vm, value, js_undefined(), [Value.from_i32(40)])!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries > 0
	assert activity.generic_fallbacks.any(it.opcode == 'get_binding_reference') == (!skip_reference
		&& (!direct_binding_reference_dispatch || checked_interpreter_operands))
}

fn test_function_var_assignments_preserve_eval_with_and_parameter_scopes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(r'
		function makeEvalCandidate(eval) {
			var selected = 100;
			return function assign(value) { "use strict"; return selected = (eval(), value); };
		}
		function checkWith() {
			var selected = 100;
			const scope = {selected: 2};
			let assign;
			with (scope) {
				assign = function () { "use strict"; return selected = (delete scope.selected, 42); };
			}
			try { assign(); } catch (error) { return error instanceof ReferenceError && selected === 100; }
			return false;
		}
		var fromDefault = 9;
		function makeWithDefault(read = () => fromDefault) {
			var fromDefault = 3;
			return [read, function (value) { "use strict"; return fromDefault = value; }];
		}
		const [read, write] = makeWithDefault();
		const assignFromEvalScope = makeEvalCandidate(() => 0);
		const passed = assignFromEvalScope(42) === 42 && checkWith() && read() === 9
			&& write(42) === 42 && read() === 9;
		[passed, assignFromEvalScope, write];
	', vm.realm(), 'fixed-function-var-dynamic-scopes.js', unsafe { nil })!
	result := vm.run(mut script) or {
		if is_throw_completion(err) {
			thrown := thrown_value(err)
			if thrown.is_object() { panic(thrown.as_object().error_message() or { thrown.str() }) }
		}
		panic(err.msg())
	}
	mut results := result.as_object()
	assert results.get(mut vm, PropertyName.from_number(0))!.as_bool()
	for index in [u32(1), u32(2)] {
		value := results.get(mut vm, PropertyName.from_number(index))!
		callable := value.as_object().callable() or { panic('Missing assignment function') }
		assert callable is ECMAScriptFunction
		executable := (callable as ECMAScriptFunction).executable
		assert executable.instructions.any(it.op == .get_binding_reference)
	}
}

fn test_strict_function_preserves_an_intervening_with_scope() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(r'
		function checkWith() {
			let selected = 100;
			const scope = {selected: 1};
			let assign;
			with (scope) {
				assign = function () {
					"use strict";
					return selected = (delete scope.selected, 42);
				};
			}
			let threw = false;
			try { assign(); } catch (error) { threw = error instanceof ReferenceError; }
			return threw && selected === 100 && !Object.hasOwn(scope, "selected");
		}
		checkWith();
	', vm.realm(), 'fixed-binding-with.js', unsafe { nil })!
	assert vm.run(mut script)!.as_bool()
}
