// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const fast_filter = os.getenv('VOX_LIBJS_FAST_FILTER') != '0'
const trace_filter = os.getenv('VOX_LIBJS_TRACE_FILTER') == '1'

// ArrayPrototype.cpp::filter. Species starts at length zero; only live present
// indices are visited, and selected values are defined densely without setters.
fn array_prototype_filter(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	callback := vm.argument(0)
	if !callback.is_function() { return vm.throw_error_type(.type_error, .not_a_function, callback.str()) }
	this_argument := vm.argument(1)
	mut result := array_species_create(mut vm, object, 0)!
	// One buffer per invocation, including recursive filters.
	mut snapshot := if fast_filter { unsafe { &Value(C.alloca(3 * uint(sizeof(Value)))) } }
		else { unsafe { &Value(nil) } }
	source := Value.from_object(object)
	mut target := u64(0)
	for index := u64(0); index < length; index++ {
		vm.consume_execution_budget()!
		key := array_index_key(index)
		mut value := js_undefined()
		if fast_filter {
			element, present := object.read_present_array_index(mut vm, key)!
			if !present { continue }
			value = element
		} else {
			if !object.has_property_checked(mut vm, key)! { continue }
			value = object.get(mut vm, key)!
		}
		// Resolve after getters. Only callees that copy into their own frames
		// may borrow the buffer, since arguments can escape the callback.
		index_value := Value.from_f64(f64(index))
		callee := if fast_filter { borrowing_call_target(callback) } else { none }
		selected := if fn_object := callee {
			unsafe {
				snapshot[0] = value
				snapshot[1] = index_value
				snapshot[2] = source
			}
			if trace_filter { eprintln('VOX_FILTER stack') }
			args := unsafe { borrow_argument_values(snapshot, 3) }
			call_resolved_function(mut vm, fn_object, this_argument, args)!
		} else {
			call(mut vm, callback, this_argument, [value, index_value, source])!
		}
		if selected.to_boolean() {
			result.create_data_property_or_throw(mut vm, array_index_key(target), value)!
			target++
		}
	}
	return Value.from_object(result)
}
