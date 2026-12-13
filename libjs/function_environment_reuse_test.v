module libjs

import os
import rand

fn environment_reuse_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'environment-reuse.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100000})
}

fn test_empty_function_environment_reuse_clears_old_references_and_reports_roots() {
	set_function_environment_reuse_for_testing(true)
	mut stack := InterpreterStack.new()
	mut first := stack.allocate_reusable(5, [], 0)?
	mut environment := FunctionEnvironment.create(none)
	environment.this_value = Value.from_i32(42)
	environment.new_target = Value.from_i32(43)
	first.cached_call_environment = environment
	first.call_environment = environment
	stack.deallocate(0)
	second := stack.allocate_reusable(5, [], 0)?
	assert voidptr(second.cached_call_environment?) == voidptr(environment)
	assert second.call_environment == none
	assert environment.outer == none && environment.function_object == none
	assert environment.this_value.is_undefined() && environment.new_target.is_undefined()
	mut roots := HeapRoots{}
	second.visit_roots(mut roots)
	assert roots.contains(voidptr(environment))
	stack.deallocate(0)
}

fn test_empty_call_environment_can_allocate_its_first_binding_after_reuse() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut stack := InterpreterStack.new()
	mut frame := stack.allocate_reusable(5, [], 0)?
	environment := vm.obtain_call_environment(mut frame, none)
	assert environment.bindings.len == 0 && environment.bindings.data == unsafe { nil }
	stack.deallocate(0)
	mut next := stack.allocate_reusable(5, [], 0)?
	mut reused := vm.obtain_call_environment(mut next, none)
	assert voidptr(reused) == voidptr(environment)
	name := utf16_string('first')
	reused.create_mutable_binding(mut vm, name, false)!
	reused.initialize_binding(mut vm, name, Value.from_i32(42), .normal)!
	assert reused.get_binding_value(mut vm, name, true)!.as_double() == 42
	stack.deallocate(0)
}

fn test_small_private_function_environment_reuses_clean_binding_storage() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut stack := InterpreterStack.new()
	mut first := stack.allocate_reusable(5, [], 0)?
	mut environment := vm.obtain_call_environment(mut first, none)
	name := utf16_string('previous')
	environment.create_mutable_binding(mut vm, name, false)!
	environment.initialize_binding(mut vm, name, Value.from_object(vm.global_object()), .normal)!
	storage := environment.bindings.data
	pooled_bytes := first.recycled_context_bytes()
	stack.deallocate(0)
	assert stack.recycled_bytes == pooled_bytes
	mut second := stack.allocate_reusable(5, [], 0)?
	assert stack.recycled_bytes == 0
	mut reused := vm.obtain_call_environment(mut second, none)
	assert voidptr(reused) == voidptr(environment)
	assert reused.bindings.data == storage && reused.bindings.len == 0
	assert reused.serial_number == 0 && !reused.has_binding_named(name)
	assert unsafe { (&DeclarativeBinding(storage)).value.cell() } == unsafe { nil }
	replacement := utf16_string('replacement')
	reused.create_immutable_binding(mut vm, replacement, true)!
	reused.initialize_binding(mut vm, replacement, Value.from_i32(42), .normal)!
	assert reused.bindings.data == storage
	assert reused.get_binding_value(mut vm, replacement, true)!.as_double() == 42
	stack.deallocate(0)
}

fn test_large_binding_storage_stays_out_of_the_frame_pool() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut stack := InterpreterStack.new()
	mut frame := stack.allocate_reusable(5, [], 0)?
	mut environment := vm.obtain_call_environment(mut frame, none)
	environment.bindings = []DeclarativeBinding{cap: reusable_call_binding_capacity + 1}
	stack.deallocate(0)
	reused := stack.allocate_reusable(5, [], 0)?
	assert voidptr(reused) == voidptr(frame) && reused.cached_call_environment == none
	stack.deallocate(0)
}

fn test_function_environment_reuse_executes_and_preserves_escaping_this_closures() {
	for enabled in [false, true] {
		set_function_environment_reuse_for_testing(enabled)
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		vm.diagnose_native_code(true)!
		assert environment_reuse_eval(mut vm, 'function plus(a){return a+1}plus(40);plus(41);plus(42)')!.as_double() == 43
		activity := vm.diagnose_native_code(false)!
		assert (activity.function_environments_reused > 0) == enabled
		assert environment_reuse_eval(mut vm, 'function outer(){return ()=>this.n}var a=outer.call({n:41}),b=outer.call({n:42});a()===41&&b()===42')!.as_bool()
		assert environment_reuse_eval(mut vm, 'function local(n){let x=n;return ()=>x}var c=local(41),d=local(42);c()===41&&d()===42')!.as_bool()
		assert vm.interpreter_stack().depth() == 0
	}
	set_function_environment_reuse_for_testing(true)
}

fn test_generated_code_recycles_environments_after_reading_this_and_new_target() {
	directory := os.join_path(os.temp_dir(), 'vox-native-this-environment-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := '
		"use strict";
		function read() { return this.value; }
		function target() { return new.target; }
		const first = {value: 40, read}, second = {value: 2, read};
		let result;
		for (let index = 0; index < 32; index++) {
			result = first.read() + second.read();
			if (target() !== undefined) throw "Unexpected new.target";
		}
		result;
	'
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache_with_options(directory,
			if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' },
			NativeCodeCacheOptions{generated_code_identity: true})!
		vm.diagnose_native_code(true)!
		assert environment_reuse_eval(mut vm, source)!.as_double() == 42
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		assert activity.function_environments_allocated <= 2
		assert activity.function_environments_reused >= 94
		assert activity.direct_call_this_initializations == if direct_call_this_initialization { u64(96) } else { u64(0) }
		assert activity.ordinary_function_body_entries == if specialize_ordinary_function_calls { u64(96) } else { u64(0) }
		if visit == 1 {
			assert stats.cache_hits == 3 && stats.cache_misses == 0
			assert stats.compiler_invocations == 0 && activity.entries == 97
		}
		vm.close_native_code()!
	}
}

fn test_call_environment_initialization_preserves_receivers_and_new_target() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert environment_reuse_eval(mut vm, '
		function sloppy(value) { return this.valueOf() === value }
		function strict() { "use strict"; return this }
		function target() {
			"use strict";
			if (new.target === undefined) return this;
			return {constructor: new.target, receiver: this};
		}
		function outer() { return () => this.value }
		class Base { constructor() { this.value = 42 } }
		class Derived extends Base {
			constructor() { super(); this.arrow = () => this.value }
		}
		class Early extends Base {
			constructor() { this.value = 41; super() }
		}
		const first = {value: 41}, second = {value: 42};
		const saved = outer.call(first), other = outer.call(second);
		const constructed = new target(), derived = new Derived();
		let blocked = false;
		try { new Early() } catch (error) { blocked = error instanceof ReferenceError }
		sloppy.call(17, 17) && sloppy.call(undefined, globalThis) &&
			strict.call(null) === null && strict.call(undefined) === undefined &&
			constructed.constructor === target && constructed.receiver instanceof target &&
			target.call(second) === second && target.call(first) === first &&
			saved() === 41 && other() === 42 && derived.arrow() === 42 && blocked;
	')!.as_bool()
}

fn test_ordinary_calls_keep_their_defaults_after_constructing_with_the_same_body() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert environment_reuse_eval(mut vm, '
		"use strict";
		function probe(value) {
			const target = new.target;
			if (target !== undefined) {
				this.saved = () => [target, this, value];
				return;
			}
			return [target, this, value];
		}
		const receiver = {probe};
		const object = new probe(21);
		const ordinary = receiver.probe(42);
		const another = new probe(7);
		const saved = object.saved();
		ordinary[0] === undefined && ordinary[1] === receiver && ordinary[2] === 42 &&
			saved[0] === probe && saved[1] === object && saved[2] === 21 &&
			another.saved()[1] === another && another.saved()[2] === 7;
	')!.as_bool()
	assert vm.interpreter_stack().depth() == 0
}

fn test_escaping_mapped_arguments_keep_parameters_through_later_calls() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert environment_reuse_eval(mut vm, '
		function mapped(value) { return arguments; }
		var first = mapped(41), second = mapped(42);
		first[0] = 10; second[0] === 42 && first[0] === 10
	')!.as_bool()
}

@[heap]
struct SavedCallEnvironments {
mut:
	environments []Environment
}

fn test_environment_and_native_frame_exposure_keep_original_this_bindings_after_return() {
	for mode in 0 .. 7 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		mut saved := &SavedCallEnvironments{}
		capture := NativeFunction.create(mut vm,vm.realm(),vm.realm().function_prototype,fn [mode,mut saved] (mut vm VM) !Value {
			mut environment := ?Environment(none)
			if mode == 0 { environment = vm.lexical_environment() }
			else if mode == 1 { environment = vm.variable_environment() }
			else if mode == 2 { environment = vm.running_execution_context().lexical_environment }
			else if mode == 3 { environment = vm.current_context().copy().lexical_environment }
			else if mode == 4 {
				mut roots := HeapRoots{}
				vm.current_context().visit_roots(mut roots)
				environment = vm.current_context().lexical_environment
			} else if mode == 5 {
				vm.resolve_binding(utf16_string('capture'),false,none)!
				environment = vm.current_context().lexical_environment
			} else {
				environment = get_this_environment(vm)
			}
			saved.environments << environment or { return error('missing environment') }
			return js_undefined()
		},0,PropertyName.from_str('capture'),none)
		mut global := vm.global_object()
		global.define_direct_property(PropertyName.from_str('capture'),Value.from_object(capture.object),7)
		assert environment_reuse_eval(mut vm,'function run(){capture();return 0}run.call({n:41});run.call({n:42})')!.as_double() == 0
		assert saved.environments.len == 2
		assert environment_identity(saved.environments[0]) != environment_identity(saved.environments[1])
		for index, environment in saved.environments {
			value := environment.get_this_binding(mut vm)!
			assert value.as_object().get(mut vm,PropertyName.from_str('n'))!.as_double() == 41 + index
		}
		assert vm.interpreter_stack().depth() == 0
	}
}

fn test_child_context_scopes_protect_their_callers_empty_environment() {
 mut vm:=VM.create()
 mut caller:=create_simple_execution_context(mut vm)
 environment:=FunctionEnvironment.create(caller.lexical_environment)
 caller.lexical_environment=Environment(environment)
 caller.call_environment=environment
 scope:=DeclarativeEnvironment.create(caller.lexical_environment)
 mut child:=ExecutionContext.create(0,[],0)
 child.lexical_environment=Environment(scope)
 vm.push_execution_context(mut child)
 assert environment.call_reuse_exposed
 vm.pop_execution_context()
}
