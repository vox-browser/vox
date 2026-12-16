// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const array_reduce_stack_arguments = os.getenv('VOX_LIBJS_REDUCE_STACK_ARGUMENTS') != '0'
const trace_reduce_arguments = os.getenv('VOX_LIBJS_TRACE_REDUCE') == '1'

$if test {
	__global reduce_stack_calls u64
}

// Runtime/ArrayPrototype.cpp::reduce/reduce_right. Snapshot length, then use
// live HasProperty/Get for both the initial seed and each subsequent element.
fn array_prototype_reduce(mut vm VM) !Value { return array_reduce(mut vm, false) }
fn array_prototype_reduce_right(mut vm VM) !Value { return array_reduce(mut vm, true) }

fn array_reduce(mut vm VM, reverse bool) !Value {
	object, length := array_receiver(mut vm)!
	callback := vm.argument(0)
	if !callback.is_function() { return vm.throw_error_type(.type_error, .not_a_function, callback.str()) }
	mut accumulator := vm.argument(1)
	mut seeded := vm.argument_count() > 1
	source := Value.from_object(object)
	// Each reduction owns one buffer, including nested reductions.
	mut snapshot := if array_reduce_stack_arguments { unsafe { &Value(C.alloca(4 * uint(sizeof(Value)))) } }
		else { unsafe { &Value(nil) } }
	// An exclusive remaining range avoids a signed -1 sentinel and keeps all
	// indices through 2^53-2 representable in either direction.
	mut remaining := length
	for remaining > 0 {
		vm.consume_execution_budget()!
		index := if reverse { remaining - 1 } else { length - remaining }
		remaining--
		value, present := object.read_present_array_index(mut vm, array_index_key(index))!
		if !present { continue }
		if !seeded {
			accumulator = value
			seeded = true
			continue
		}
		index_value := Value.from_f64(f64(index))
		// Reading the element can run a getter. Resolve the callback only
		// now and lend storage only to callees that copy into their frames.
		if array_reduce_stack_arguments {
			if target := borrowing_call_target(callback) {
				unsafe {
					snapshot[0] = accumulator
					snapshot[1] = value
					snapshot[2] = index_value
					snapshot[3] = source
				}
				$if test { reduce_stack_calls++ }
				if trace_reduce_arguments { eprintln('VOX_REDUCE stack') }
				arguments := unsafe { borrow_argument_values(snapshot, 4) }
				accumulator = call_resolved_function(mut vm, target, js_undefined(), arguments)!
				continue
			}
		}
		accumulator = call(mut vm, callback, js_undefined(), [accumulator, value, index_value, source])!
	}
	if !seeded { return vm.throw_error_type(.type_error, .reduce_no_initial) }
	return accumulator
}
