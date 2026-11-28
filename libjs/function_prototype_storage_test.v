// SPDX-License-Identifier: BSD-2-Clause
module libjs

import platform

fn prototype_storage_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'function-prototype-storage.js', unsafe { nil })!
	return vm.run(mut script)
}

fn test_ordinary_function_prototype_is_created_once_and_reflects_as_a_data_property() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	function := prototype_storage_eval(mut vm, 'function F(){}; F')!.as_object()
	index := function.find_own_property(function_prototype_key)
	assert function.own_property_keys().map(it.str()) == ['length', 'name', 'prototype']
	assert function.properties[index].lazy_function_prototype == !eager_function_prototypes

	assert prototype_storage_eval(mut vm, '
		var child = Object.create(F);
		function read(value) { return value.prototype; }
		var first = read(child);
		var descriptor = Object.getOwnPropertyDescriptor(F, "prototype");
		var constructor = Object.getOwnPropertyDescriptor(first, "constructor");
		var instance = new F();
		read(child) === first && read(F) === first &&
			descriptor.value === first && descriptor.writable &&
			!descriptor.enumerable && !descriptor.configurable &&
			constructor.value === F && constructor.writable &&
			!constructor.enumerable && constructor.configurable &&
			Object.getPrototypeOf(first) === Object.prototype &&
			Object.getPrototypeOf(instance) === first && instance instanceof F;
	')!.as_bool()
	assert !function.properties[index].lazy_function_prototype
}

fn test_unused_function_prototypes_can_be_replaced_and_generator_prototypes_stay_distinct() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert prototype_storage_eval(mut vm, '
		function F() {}
		function G() {}
		var replacement = {};
		function write(fn) { fn.prototype = replacement; }
		write(G);
		write(F);
		var fresh = function () {};
		Object.defineProperty(fresh, "prototype", { value: replacement, writable: false });
		function* one() { yield 1; }
		function* two() { yield 2; }
		F.prototype === replacement && Object.getPrototypeOf(new F()) === replacement &&
			fresh.prototype === replacement && !delete fresh.prototype &&
			!Object.getOwnPropertyDescriptor(fresh, "prototype").writable &&
			one.prototype !== two.prototype && !Object.hasOwn(one.prototype, "constructor") &&
			Object.getPrototypeOf(one()) === one.prototype && one().next().value === 1;
	')!.as_bool()
}

fn test_function_prototype_materialized_in_scratch_survives_arena_release() {
	$if prealloc {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		function := prototype_storage_eval(mut vm, '(function(){})')!.as_object()
		mut scratch := platform.new_arena('function-prototype-storage-test')
		entry := scratch.enter()
		prototype := function.get_without_side_effects(function_prototype_key).as_object()
		scratch.leave(entry)
		scratch.release()
		assert voidptr(function.get(mut vm, function_prototype_key)!.as_object()) == voidptr(prototype)
		assert voidptr(prototype.get(mut vm, function_constructor_key)!.as_object()) == voidptr(function)
	}
}
