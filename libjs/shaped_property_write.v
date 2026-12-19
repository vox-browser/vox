// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const native_shaped_property_writes = os.getenv('VOX_LIBJS_NATIVE_SHAPED_PROPERTY_WRITES') != '0'
const interpreted_shaped_property_writes = os.getenv('VOX_LIBJS_INTERPRETED_SHAPED_PROPERTY_WRITES') != '0'
const shaped_hint_write_mask = if shaped_hint_accessor_metadata {
	attribute_writable | shape_accessor
} else {
	attribute_writable
}

fn native_write_shaped_property(mut vm VM, frame &ExecutionContext, executable &Executable, pc u32,
	slots &OperandSlots) bool {
	length := u64(frame.values.len)
	if u64(slots.lhs) >= length || u64(slots.rhs) >= length || u64(slots.src) >= length {
		return false
	}
	values := unsafe { &Value(frame.values.data) }
	left := unsafe { values[slots.lhs] }
	source := unsafe { values[slots.src] }
	if !left.is_object() || source.is_special_empty_value() { return false }
	return write_shaped_property(mut vm, executable, pc, unsafe { &Object(left.bits) },
		unsafe { values[slots.rhs] }, source)
}

// A matching hint on a packed ordinary object locates a live own property.
// Callers have charged the instruction and checked the source value.
// Rejected stores leave the object and hint unchanged for ordinary PutValue.
fn write_shaped_property(mut vm VM, executable &Executable, pc u32, object &Object, key Value,
	source Value) bool {
	if executable.property_hints.len != executable.instructions.len { return false }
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
	if property.attributes & shaped_hint_write_mask != attribute_writable { return false }
	if !key.is_string() || !shaped_string_key_matches(property.key, unsafe { &PrimitiveString(key.bits) }) {
		return false
	}
	mut packed := unsafe { &Value(object.properties.data) }
	previous := unsafe { packed[position] }
	if (!shaped_hint_accessor_metadata && previous.is_accessor())
		|| u64(previous.bits) == lazy_function_prototype_bits {
		return false
	}
	vm.note_intrinsic_mutation(voidptr(object))
	unsafe { packed[position] = source }
	return true
}
