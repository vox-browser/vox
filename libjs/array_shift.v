// SPDX-License-Identifier: BSD-2-Clause
module libjs

// ArrayPrototype.cpp's packed/holey predicates, adapted to property vectors.
fn array_shift_storage_is_ordinary(object &Object) bool {
	return object.exotic_slots.proxy_object == none && object.exotic_object_slots().host_properties == none
		&& object.exotic_object_slots().legacy_platform_object == none && object.exotic_object_slots().typed_array == none
		&& object.exotic_slots.string_object == none && object.exotic_slots.arguments_object == none
}

fn (mut object Object) try_shift_array_storage(mut vm VM, length u64) ?Value {
	mut array := object.array_object or { return none }
	if length == 0 || u64(array.length) != length || !array.length_writable
		|| !array_shift_storage_is_ordinary(&object) || object.has_indexed_properties
		|| vm.did_reach_stack_space_limit() {
		return none
	}
	dense := object.has_dense_array_properties()
	mut indexed_count := u64(0)
	mut has_first := false
	if dense {
		indexed_count = u64(object.properties.len)
		has_first = indexed_count != 0
	} else {
		if object.property_shape != unsafe { nil } { return none }
		for property in object.dictionary_properties() {
			if !is_array_index_key(property.key) { continue }
			if u64(property.key.number) >= length || property.value.is_accessor()
				|| property.value.is_special_empty_value() || !property.writable
				|| !property.enumerable || !property.configurable {
				return none
			}
			indexed_count++
			if property.key.number == 0 { has_first = true }
		}
	}
	if indexed_count > length { return none }

	mut prototype_holders := u64(0)
	if indexed_count != length {
		// A present value moving into a hole creates an own property. Neither
		// HasProperty nor Set may encounter an inherited indexed property.
		if !object.extensible { return none }
		mut prototype := object.prototype
		for {
			parent := prototype or { break }
			// Bound qualification for unusually deep host-created chains.
			if prototype_holders == 64 || !array_shift_storage_is_ordinary(parent) {
				return none
			}
			for index in 0 .. parent.properties.len {
				if is_array_index_key(parent.own_key_at(index)) { return none }
			}
			prototype_holders++
			prototype = parent.prototype
		}
	}
	// Preserve the generic loop's iteration and HasProperty budget charges.
	// If it could exhaust the budget, keep its partial-mutation behavior.
	present_after_first := indexed_count - if has_first { u64(1) } else { u64(0) }
	holes_after_first := length - 1 - present_after_first
	charge := 2 * (length - 1) + holes_after_first * prototype_holders
	if vm.instruction_budget_active {
		if vm.instruction_budget < charge { return none }
		vm.instruction_budget -= charge
	}
	if dense {
		mut values := object.shaped_values()
		if values.len == 0 {
			array.length--
			return js_undefined()
		}
		first := values[0]
		for index in 1 .. values.len { values[index - 1] = values[index] }
		object.truncate_dense_array_properties(values.len - 1)
		array.length--
		return first
	}
	mut properties := object.dictionary_properties()
	mut first := js_undefined()
	mut write := 0
	for read in 0 .. object.properties.len {
		mut property := properties[read]
		if is_array_index_key(property.key) {
			if property.key.number == 0 {
				first = property.value
				continue
			}
			property.key = PropertyName.from_number(property.key.number - 1)
		}
		properties[write] = property
		write++
	}
	// Clear the unused cell for conservative collectors, as ArraySetLength does.
	for index in write .. object.properties.len { properties[index] = OwnProperty{} }
	unsafe { properties.len = write }
	object.set_dictionary_properties(properties)
	array.length--
	return first
}

fn array_prototype_shift(mut vm VM) !Value {
	mut object, length := array_receiver(mut vm)!
	if length == 0 {
		object.set(mut vm, vm.length_key(), Value.from_i32(0), .yes)!
		return js_undefined()
	}
	if first := object.try_shift_array_storage(mut vm, length) { return first }
	first := object.get(mut vm, array_index_key(0))!
	for index := u64(1); index < length; index++ {
		vm.consume_execution_budget()!
		from := array_index_key(index)
		to := array_index_key(index - 1)
		if object.has_property_checked(mut vm, from)! { object.set(mut vm, to, object.get(mut vm, from)!, .yes)! }
		else { object.delete_property_or_throw(mut vm, to)! }
	}
	object.delete_property_or_throw(mut vm, array_index_key(length - 1))!
	object.set(mut vm, vm.length_key(), Value.from_f64(f64(length - 1)), .yes)!
	return first
}
