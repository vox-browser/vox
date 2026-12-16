// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const fast_array_predicates = os.getenv('VOX_LIBJS_FAST_PREDICATES') != '0'
const trace_array_predicates = os.getenv('VOX_LIBJS_TRACE_PREDICATES') == '1'

enum ArrayPredicate {
	find
	some
	every
}

fn array_prototype_find(mut vm VM) !Value { return array_predicate_query(mut vm, .find) }
fn array_prototype_some(mut vm VM) !Value { return array_predicate_query(mut vm, .some) }

// ArrayPrototype.cpp. Snapshot length once, but read each element live.
// Find visits holes with Get. Some and every first check HasProperty.
fn array_predicate_query(mut vm VM, method ArrayPredicate) !Value {
	object, length := array_receiver(mut vm)!
	callback := vm.argument(0)
	if !callback.is_function() { return vm.throw_error_type(.type_error, .not_a_function, callback.str()) }
	this_argument := vm.argument(1)
	source := Value.from_object(object)
	// Each nested invocation owns a separate buffer for the entire loop.
	mut snapshot := if fast_array_predicates { unsafe { &Value(C.alloca(3 * uint(sizeof(Value)))) } }
		else { unsafe { &Value(nil) } }
	for index := u64(0); index < length; index++ {
		vm.consume_execution_budget()!
		key := array_index_key(index)
		mut value := js_undefined()
		if method == .find {
			value = object.get(mut vm, key)!
		} else if fast_array_predicates {
			element, present := object.read_present_array_index(mut vm, key)!
			if !present { continue }
			value = element
		} else {
			if !object.has_property_checked(mut vm, key)! { continue }
			value = object.get(mut vm, key)!
		}
		// Resolve after observable reads. Only frame-copying callees borrow.
		index_value := Value.from_f64(f64(index))
		callee := if fast_array_predicates { borrowing_call_target(callback) } else { none }
		result := if target := callee {
			unsafe {
				snapshot[0] = value
				snapshot[1] = index_value
				snapshot[2] = source
			}
			if trace_array_predicates { eprintln('VOX_PREDICATE stack ${method}') }
			args := unsafe { borrow_argument_values(snapshot, 3) }
			call_resolved_function(mut vm, target, this_argument, args)!
		} else {
			call(mut vm, callback, this_argument, [value, index_value, source])!
		}
		if result.to_boolean() != (method == .every) {
			return if method == .find { value } else { Value.from_bool(method == .some) }
		}
	}
	return if method == .find { js_undefined() } else { Value.from_bool(method == .every) }
}
