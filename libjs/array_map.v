// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const array_map_stack_arguments = os.getenv('VOX_LIBJS_MAP_STACK_ARGUMENTS') != '0'

// Runtime/ArrayPrototype.cpp::map. Capture length, validate the callback before
// species construction, then observe live inherited indices and accessors.
fn array_prototype_map(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	callback := vm.argument(0)
	if !callback.is_function() { return vm.throw_error_type(.type_error, .not_a_function, callback.str()) }
	callback_object := unsafe { &Object(callback.bits) }
	this_argument := vm.argument(1)
	constructor := array_species_constructor(mut vm, object)!
	mut result := array_create_with_species_constructor(mut vm, constructor, length)!
	mut fresh := constructor.is_undefined()
	if !fresh && constructor.is_object() {
		if intrinsic := vm.realm().array_constructor {
			fresh = voidptr(constructor.as_object()) == voidptr(intrinsic)
		}
	}
	append_elements := fresh && use_fresh_array_storage()
	// A synchronous callee that copies its arguments can reuse this buffer.
	// Allocate it once so a long map does not grow the native stack per element.
	mut snapshot := if array_map_stack_arguments { unsafe { &Value(C.alloca(3 * uint(sizeof(Value)))) } }
		else { unsafe { &Value(nil) } }
	object_value := Value.from_object(object)
	for index := u64(0); index < length; index++ {
		vm.consume_execution_budget()!
		key := array_index_key(index)
		value, present := object.read_present_array_index(mut vm, key)!
		if !present { continue }
		// Resolve the live callable after the element read, which may invoke a
		// getter. Only concrete frame-owning callees can borrow this storage.
		target := if array_map_stack_arguments { callback_object.callable() } else { none }
		index_value := Value.from_f64(f64(index))
		mapped := if callable := target {
			arguments := if callable_copies_arguments(callable) && callback_object.exotic_slots.proxy_object == none {
				unsafe {
					snapshot[0] = value
					snapshot[1] = index_value
					snapshot[2] = object_value
				}
				if mut tier := vm.native_tier {
					if tier.diagnostics { tier.activity.map_stack_argument_calls++ }
				}
				unsafe { borrow_argument_values(snapshot, 3) }
			} else {
				[value, index_value, object_value]
			}
			call_resolved_function(mut vm, callable, this_argument, arguments)!
		} else {
			call(mut vm, callback, this_argument, [value, index_value, object_value])!
		}
		if append_elements {
			// Intrinsic construction returns an unpublished array with the
			// final length. Ascending indices are unique even across holes.
			result.append_fresh_array_index(key, mapped)
		} else {
			result.create_data_property_or_throw(mut vm, key, mapped)!
		}
	}
	return Value.from_object(result)
}
