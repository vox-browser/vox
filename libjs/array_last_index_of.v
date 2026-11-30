// SPDX-License-Identifier: BSD-2-Clause
module libjs

import math

// Runtime/ArrayPrototype.cpp::last_index_of. Keep the relative index as a
// double until it is bounded; huge negative values must never reach a cast.
fn array_prototype_last_index_of(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	if length == 0 {
		return Value.from_i32(-1)
	}
	search := vm.argument(0)
	from := if vm.argument_count() >= 2 {
		vm.argument(1).to_integer_or_infinity(mut vm)!
	} else {
		f64(length - 1)
	}
	index := if from >= 0 {
		u64(math.min(from, f64(length - 1)))
	} else {
		relative := f64(length) + from
		if relative < 0 {
			return Value.from_i32(-1)
		}
		u64(relative)
	}
	// LengthOfArrayLike is at most 2^53 - 1, so this one-past cursor fits u64.
	// An unsigned cursor also preserves array-like indices above signed limits.
	mut end := index + 1
	for end > 0 {
		vm.consume_execution_budget()!
		end--
		value, present := object.read_present_array_index(mut vm, array_index_key(end))!
		if present && is_strictly_equal(search, value) {
			return Value.from_f64(f64(end))
		}
	}
	return Value.from_i32(-1)
}
