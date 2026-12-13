module libjs

fn indexed_storage_fixture() (&VM, &Object) {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	assert object.enable_indexed_properties()
	return vm, object
}

fn test_indexed_ordinary_storage_observes_add_delete_reinsert_and_value_changes() {
	mut vm, mut object := indexed_storage_fixture()
	key := PropertyName.from_str('answer')
	assert object.get(mut vm, key)!.is_undefined()
	object.define_direct_property(key, Value.from_i32(42), 7)
	assert object.get(mut vm, key)!.as_double() == 42
	for index in 0 .. 100 {
		other := PropertyName.from_str('field${index}')
		object.define_direct_property(other, Value.from_i32(i32(index)), 7)
		assert object.get(mut vm, key)!.as_double() == 42
		assert object.internal_delete(other)
	}
	object.define_direct_property(key, Value.from_i32(43), 7)
	assert object.get(mut vm, key)!.as_double() == 43
	assert object.internal_delete(key)
	assert object.get(mut vm, key)!.is_undefined()
	object.define_direct_property(key, Value.from_i32(44), 0)
	assert object.get(mut vm, key)!.as_double() == 44
	assert !object.internal_delete(key)
}

fn test_indexed_storage_keeps_key_identity_and_recovers_from_whole_vector_replacement() {
	mut vm, mut object := indexed_storage_fixture()
	first := Symbol.create(utf16_string('x'), .unique)
	second := Symbol.create(utf16_string('x'), .unique)
	keys := [PropertyName.from_symbol(first), PropertyName.from_symbol(second),
		PropertyName.from_number(1), PropertyName.from_str('01'),
		PropertyName.from_utf16(utf16_string_from_code_units([u16(0xd800)])),
		PropertyName.from_utf16(utf16_string_from_code_units([u16(0xd801)]))]
	for index, key in keys { object.define_direct_property(key, Value.from_i32(i32(index)), 7) }
	for index, key in keys {
		assert object.get(mut vm, key)!.as_double() == index
	}
	mut replacement := object.dictionary_properties().clone()
	replacement.reverse_in_place()
	object.set_dictionary_properties(replacement)
	for index, key in keys {
		assert object.get(mut vm, key)!.as_double() == index
	}
	// Dictionary lookups still read the live key after an in-place edit.
	mut ordinary := Object.create(vm.realm(), none)
	ordinary.define_direct_property(keys[2], Value.from_i32(7), 7)
	ordinary.use_dictionary_properties(0)
	unsafe { (&OwnProperty(ordinary.properties.data))[0].key = keys[3] }
	assert ordinary.get(mut vm, keys[2])!.is_undefined()
	assert ordinary.get(mut vm, keys[3])!.as_double() == 7
}

fn test_indexed_storage_reuses_columns_when_rebuilding_after_deletion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	for index in 0 .. 49 {
		object.define_direct_property(PropertyName.from_number(u32(index)), Value.from_i32(i32(index)), attribute_configurable)
	}
	assert object.enable_indexed_properties()
	index := object.slots.indexed_properties?
	assert index.positions.keys.len == 128
	keys := index.positions.keys.data
	positions := index.positions.positions.data
	key := PropertyName.from_number(20)
	last := PropertyName.from_number(48)
	assert object.internal_delete(key)
	assert object.get(mut vm, key)!.is_undefined()
	assert object.get(mut vm, last)!.as_i32() == 48
	assert index.positions.keys.data == keys && index.positions.positions.data == positions
	object.define_direct_property(key, Value.from_i32(42), 7)
	assert object.get(mut vm, key)!.as_i32() == 42
	assert index.positions.keys.data == keys && index.positions.positions.data == positions

	object.set_dictionary_properties([object.dictionary_properties().last()])
	assert object.get(mut vm, last)!.is_undefined()
	assert object.get(mut vm, key)!.as_i32() == 42
	assert index.positions.keys.len == position_table_initial_capacity
}
