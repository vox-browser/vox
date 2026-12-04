// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const native_shaped_property_writes = os.getenv('VOX_LIBJS_NATIVE_SHAPED_PROPERTY_WRITES') != '0'

// A matching hint on a packed ordinary object locates a live own property.
// The VM has charged this instruction. Every rejected store leaves the frame,
// object and hint unchanged for the ordinary PutValue path.
fn native_write_shaped_property(frame &ExecutionContext, executable &Executable, pc u32,
	slots &OperandSlots) bool {
	length := u64(frame.values.len)
	if u64(slots.lhs) >= length || u64(slots.rhs) >= length
		|| u64(slots.src) >= length || executable.property_hints.len != executable.instructions.len {
		return false
	}
	values := unsafe { &Value(frame.values.data) }
	left := unsafe { values[slots.lhs] }
	if !left.is_object() { return false }
	object := unsafe { &Object(left.bits) }
	position := unsafe { (&u32(executable.property_hints.data))[pc] }
	if position >= u32(object.properties.len) { return false }
	shape := object.property_shape
	if shape == unsafe { nil } || shape.dense_array
		|| position >= u32(shape.metadata.len) || object.array_object != none
		|| object.slots.indexed_properties != none
		|| voidptr(object.exotic_slots) != voidptr(empty_exotic_object_slots) {
		return false
	}
	property := unsafe { &PropertyMetadata(shape.metadata.data) + position }
	if property.attributes & attribute_writable == 0 { return false }
	key := unsafe { values[slots.rhs] }
	source := unsafe { values[slots.src] }
	if !key.is_string() || source.is_special_empty_value()
		|| !shaped_string_key_matches(property.key, unsafe { &PrimitiveString(key.bits) }) {
		return false
	}
	mut packed := unsafe { &Value(object.properties.data) }
	previous := unsafe { packed[position] }
	if previous.is_accessor() || u64(previous.bits) == lazy_function_prototype_bits { return false }
	unsafe { packed[position] = source }
	return true
}
