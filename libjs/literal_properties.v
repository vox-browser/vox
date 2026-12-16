module libjs

import os

const fast_literal_data_definitions = os.getenv('VOX_LIBJS_FAST_LITERAL_DATA_DEFINITIONS') != '0'
const reserved_literal_properties = os.getenv('VOX_LIBJS_RESERVED_LITERAL_PROPERTIES') != '0'
const direct_literal_allocations = os.getenv('VOX_LIBJS_DIRECT_LITERAL_ALLOCATIONS') != '0'
const direct_function_allocations = os.getenv('VOX_LIBJS_DIRECT_FUNCTION_ALLOCATIONS') != '0'
const direct_literal_definitions = os.getenv('VOX_LIBJS_DIRECT_LITERAL_DEFINITIONS') != '0'

fn (vm &VM) allocate_object_literal(reservation u32) Value {
	realm := vm.realm()
	mut object := Object.create(realm, realm.object_prototype)
	object.reserve_properties(reservation)
	return Value.from_object(object)
}

fn (mut vm VM) allocate_array_literal(length f64) !Value {
	realm := vm.realm()
	mut array := ArrayObject.create(mut vm, realm, u64(length), realm.array_prototype_record())!
	// The following literal-element definitions can use the reserved storage.
	if length >= 0 && length <= f64(literal_property_reservation_limit) {
		array.object.reserve_properties(u32(length))
	}
	return Value.from_object(array.object)
}

fn (mut vm VM) allocate_function_literal(instruction &Instruction, executable &Executable, key Value) !Value {
	inferred := if instruction.op == .new_function_with_name {
		?Utf16String(make_function_name(key.to_property_key(mut vm)!, none))
	} else { none }
	function := create_ecmascript_function(mut vm, executable, instruction.identifier,
		instruction.strict, inferred, true)!
	return Value.from_object(function)
}

// The caller has published the current PC and charged this instruction.
// Compiled bodies can have full-width operands without a compact slot table.
fn (mut vm VM) execute_literal_allocation(mut frame ExecutionContext, instruction &Instruction,
	executable &Executable, slots &OperandSlots) !u32 {
	next := frame.program_counter + 1
	compact := slots != unsafe { nil }
	destination := if compact { u32(slots.dst) } else { instruction.dst.validated_slot(executable) }
	result := match instruction.op {
		.new_object { vm.allocate_object_literal(instruction.identifier) }
		.new_function { vm.allocate_function_literal(instruction, executable, Value{})! }
		else {
			argument := if compact { u32(slots.lhs) } else { instruction.lhs.validated_slot(executable) }
			value := frame.checked_dispatch_value(argument)!
			if value.is_special_empty_value() {
				return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
			}
			if instruction.op == .new_array { vm.allocate_array_literal(value.as_double())! }
			else { vm.allocate_function_literal(instruction, executable, value)! }
		}
	}
	// An inferred name can coerce a property key and reenter the VM. Store
	// through the live frame after that callback returns.
	frame.store_dispatch_value(destination, result)!
	return next
}

// Object and array literals define each property with CreateDataPropertyOrThrow
// on the object they just created. For an extensible ordinary object without
// the key, OrdinaryDefineOwnProperty reduces to appending a data property with
// all attributes set, which is what ValidateAndApplyPropertyDescriptor does
// there through define_direct_property. Exotic objects, existing keys (a
// duplicate literal key or an earlier accessor) and non-extensible objects keep
// the generic path.

$if test {
	__global literal_property_fast_path_disabled bool
	pub fn set_literal_property_fast_path_for_testing(enabled bool) {
		literal_property_fast_path_disabled = !enabled
	}
}

fn (object &Object) is_ordinary_for_data_definition() bool {
	return object.extensible && object.exotic_slots.proxy_object == none && object.exotic_object_slots().legacy_platform_object == none
		&& object.exotic_slots.arguments_object == none && object.exotic_object_slots().typed_array == none
		&& object.array_object == none && object.exotic_slots.string_object == none
}

// Both dispatch paths read their operands before entering this operation.
@[inline]
fn (mut vm VM) define_literal_operand(instruction &Instruction, base Value, key Value, value Value) ! {
	mut object := base.as_object()
	mut append_reserved := fast_literal_data_definitions
	$if test { if literal_property_fast_path_disabled { append_reserved = false } }
	if append_reserved && instruction.annex_b && key.is_int32()
		&& key.as_i32() == object.properties.len && object.append_reserved_literal_index(value) {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.reserved_literal_indices++ }
		}
		return
	}
	name := vm.operand_property_key(instruction.rhs, key)!
	if reserved_literal_properties && append_reserved && instruction.annex_b
		&& object.append_reserved_literal_property(name, value) {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.reserved_literal_properties++ }
		}
		return
	}
	define_literal_property(mut vm, mut object, name, value, instruction.annex_b)!
}

// The emitter proved this key is fresh. Use the ordinary shape transition
// for attribute, ownership and key checks before publishing the packed value.
fn (mut object Object) append_reserved_literal_property(key PropertyName, value Value) bool {
	index := object.properties.len
	shape := object.property_shape
	if index >= object.properties.cap || shape == unsafe { nil } || shape.dense_array
		|| !object.extensible || object.array_object != none || object.slots.indexed_properties != none
		|| voidptr(object.exotic_slots) != voidptr(empty_exotic_object_slots) || value.is_accessor() {
		return false
	}
	next := shape.transition(index, PropertyMetadata{
		key: key
		attributes: attribute_writable | attribute_enumerable | attribute_configurable
	}) or {
		// As in append_own_property, a rejected transition ends packed storage.
		object.use_dictionary_properties(index + 1)
		return false
	}
	unsafe { (&Value(object.properties.data))[index] = value }
	object.properties.len++
	object.property_shape = next
	return true
}

// Capacity came from new_array. The implicit descriptors for every packed
// index have the default attributes, so no property key or descriptor is
// needed for the next slot. A hole, full buffer or changed array takes the
// existing definition path.
fn (mut object Object) append_reserved_literal_index(value Value) bool {
	index := object.properties.len
	if index >= object.properties.cap || !object.has_dense_array_properties() || !object.extensible
		|| object.slots.indexed_properties != none || value.is_accessor()
		|| voidptr(object.exotic_slots) != voidptr(empty_exotic_object_slots) {
		return false
	}
	mut array := object.array_object or { return false }
	if !array.length_writable { return false }
	unsafe { (&Value(object.properties.data))[index] = value }
	object.properties.len++
	if u32(index) >= array.length { array.length = u32(index) + 1 }
	return true
}

fn (mut vm VM) define_literal_from_compact_slots(frame &ExecutionContext, instruction &Instruction, slots &OperandSlots) !u32 {
	next := frame.program_counter + 1
	length := u64(frame.values.len)
	if u64(slots.lhs) >= length || u64(slots.rhs) >= length || u64(slots.src) >= length {
		return error('Bytecode frame value index out of range')
	}
	values := unsafe { &Value(frame.values.data) }
	base, key, value := unsafe { values[slots.lhs] }, unsafe { values[slots.rhs] }, unsafe { values[slots.src] }
	if base.is_special_empty_value() || key.is_special_empty_value() || value.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	vm.define_literal_operand(instruction, base, key, value)!
	return next
}

// `fresh` is the compiler's proof that no earlier definition of this literal
// created the key. Otherwise one lookup decides between appending and the
// generic path; the literal object is ordinary and not an array, so appending
// needs none of define_direct_property's length or index bookkeeping.
fn define_literal_property(mut vm VM, mut object Object, key PropertyName, value Value, fresh bool) ! {
	$if test {
		if literal_property_fast_path_disabled {
			object.create_data_property_or_throw(mut vm, key, value)!
			return
		}
	}
	if object.is_ordinary_for_data_definition() && (fresh || object.find_own_property(key) < 0) {
		object.append_own_property(own_property_record(key, value, attribute_writable | attribute_enumerable | attribute_configurable))
		return
	}
	// An array literal's elements, on the array new_array created with their
	// count: ArrayObject [[DefineOwnProperty]] of an absent index on an
	// extensible array with a writable length appends it and extends the length.
	if fresh && key.kind == .number_key && object.extensible && object.slots.indexed_properties == none {
		if mut array := object.array_object {
			if array.length_writable {
				object.append_own_property(own_property_record(key, value, attribute_writable | attribute_enumerable | attribute_configurable))
				if key.number >= array.length { array.length = key.number + 1 }
				return
			}
		}
	}
	object.create_data_property_or_throw(mut vm, key, value)!
}

// ToPropertyKey returns a string or symbol argument itself. Converting it to a
// PropertyName and back allocated a new string for every literal key.
fn property_key_value(mut vm VM, value Value) !Value {
	$if test {
		if literal_property_fast_path_disabled { return value.to_property_key(mut vm)!.to_value(mut vm) }
	}
	if value.is_string() || value.is_symbol() { return value }
	return value.to_property_key(mut vm)!.to_value(mut vm)
}
