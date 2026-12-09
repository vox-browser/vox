// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

// Same-binary control: every element takes the ordinary Get.
const generic_array_includes = os.getenv('VOX_LIBJS_GENERIC_ARRAY_INCLUDES') == '1'

// ArrayPrototype.cpp::includes uses Get (including holes) and SameValueZero.
fn array_prototype_includes(mut vm VM) !Value {
	object, length := array_receiver(mut vm)!
	if length == 0 { return Value.from_bool(false) }
	needle := vm.argument(0)
	mut index := relative_array_index(mut vm, vm.argument(1), length)!
	// As in indexOf: inspect the live storage only after fromIndex coercion,
	// and leave at the first slot that is not this index's own data value.
	if !generic_array_includes && object.can_scan_array_search_storage(length) {
		for index < length {
			property := object.own_property_at(int(index))
			if !is_array_index_key(property.key) || u64(property.key.number) != index
				|| property.value.is_accessor() {
				break
			}
			// The generic loop charges one budget step per Get.
			vm.consume_execution_budget()!
			if same_value_zero(property.value, needle) { return Value.from_bool(true) }
			index++
		}
	}
	for ; index < length; index++ {
		vm.consume_execution_budget()!
		if same_value_zero(object.get(mut vm, array_index_key(index))!, needle) { return Value.from_bool(true) }
	}
	return Value.from_bool(false)
}
