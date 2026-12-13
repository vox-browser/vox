module libjs

import os

const direct_promise_species_reads = os.getenv('VOX_LIBJS_DIRECT_PROMISE_SPECIES_READS') != '0'

// Runtime/AbstractOperations.cpp::SpeciesConstructor. Native and bound
// constructors already share IsConstructor through their translated slots.
pub fn species_constructor(mut vm VM, object &Object, default_constructor &Object) !&Object {
	return select_species_constructor(mut vm, object, default_constructor, false)
}

fn promise_species_constructor(mut vm VM, object &Object) !&Object {
	return select_species_constructor(mut vm, object, vm.realm().promise_constructor_record(),
		direct_promise_species_reads)
}

fn select_species_constructor(mut vm VM, object &Object, default_constructor &Object, direct_promise_species bool) !&Object {
	assert default_constructor.callable() != none
	key := if reuse_promise_property_reads { function_constructor_key } else { PropertyName.from_str('constructor') }
	constructor := object.get(mut vm, key)!
	if constructor.is_undefined() { return default_constructor }
	if !constructor.is_object() {
		return vm.throw_error_type(.type_error, .not_a_constructor, constructor.str())
	}
	actual := constructor.as_object()
	species_key := PropertyName.from_symbol(vm.well_known_symbol_species())
	species := if direct_promise_species && voidptr(actual) == voidptr(default_constructor) {
		read_promise_species(mut vm, actual, species_key)!
	} else {
		actual.get(mut vm, species_key)!
	}
	if species.is_nullish() { return default_constructor }
	if species.is_constructor() { return species.as_object() }
	return vm.throw_error_type(.type_error, .not_a_constructor, species.str())
}

// Keep the live own lookup. Even a replacement getter can reuse the selected
// accessor, and inherited or exotic values still go through ordinary Get.
fn read_promise_species(mut vm VM, constructor &Object, key PropertyName) !Value {
	if constructor.exotic_slots.proxy_object != none || !constructor.reads_key_directly(key)
		|| !use_direct_accessor_dispatch() {
		return constructor.get(mut vm, key)
	}
	index := constructor.find_own_property(key)
	if index < 0 { return constructor.get_inherited(mut vm, key, Value.from_object(constructor)) }
	property := constructor.own_property_value(index)
	if !property.is_accessor() {
		record_direct_property_read()
		return property
	}
	accessor := property.as_accessor()
	vm.record_direct_accessor_dispatch(false)
	receiver := Value.from_object(constructor)
	if is_promise_species_getter(accessor) && !vm.did_reach_stack_space_limit() {
		stack := vm.interpreter_stack()
		if stack.top_ + frame_size_in_bytes(0) <= stack.limit {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.direct_promise_species_reads++ }
			}
			return receiver
		}
	}
	return constructor.get_accessor_value(mut vm, key, receiver, accessor)
}

@[inline]
fn is_promise_species_getter(accessor &Accessor) bool {
	if accessor.cached_value_key != none { return false }
	getter := accessor.getter or { return false }
	function := getter.callable() or { return false }
	return function is NativeFunction && voidptr(function.behaviour) == voidptr(promise_species_getter)
		&& function.raw_function_index == none
}
