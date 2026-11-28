module libjs

import platform

fn test_dense_arrays_pack_default_indices_and_retain_trailing_holes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	values := []Value{len: 128, init: Value.from_i32(i32(index))}
	mut array := ArrayObject.create_from(mut vm, vm.realm(), values, vm.realm().array_prototype_record())!
	mut object := array.object
	assert object.has_dense_array_properties()
	assert object.shaped_values().element_size == sizeof(Value)
	assert object.properties.cap == values.len
	last := PropertyName.from_number(127)
	object.set(mut vm, last, Value.from_i32(42), .yes)!
	assert object.pop_dense_array_element(128)?.as_i32() == 42
	assert object.has_dense_array_properties() && array.length == 127
	object.set(mut vm, vm.length_key(), Value.from_i32(130), .yes)!
	assert !object.has_own_property(last) && object.properties.len == 127
	assert object.create_data_property(mut vm, last, js_undefined())!
	assert object.has_own_property(last) && array.length == 130
	assert object.has_dense_array_properties() && object.internal_delete(last)
	assert object.properties.len == 127 && array.length == 130
	object.set(mut vm, vm.length_key(), Value.from_i32(2), .yes)!
	assert object.has_dense_array_properties() && object.properties.len == 2
	assert object.own_property_keys().map(it.str()) == ['0', '1', 'length']
	assert object.get(mut vm, PropertyName.from_number(1))!.as_i32() == 1
}

fn test_dense_arrays_materialize_exact_descriptors_for_interrupted_indices() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for change in ['hole', 'sparse', 'symbol', 'readonly', 'accessor'] {
		mut array := ArrayObject.create_from(mut vm, vm.realm(), [Value.from_i32(1), Value.from_i32(2),
			Value.from_i32(3)], vm.realm().array_prototype_record())!
		mut object := array.object
		first := PropertyName.from_number(0)
		assert object.has_dense_array_properties()
		match change {
			'hole' { assert object.internal_delete(PropertyName.from_number(1)) }
			'sparse' { assert object.create_data_property(mut vm, PropertyName.from_number(6), js_null())! }
			'symbol' { assert object.create_data_property(mut vm, PropertyName.from_symbol(vm.well_known_symbol_iterator()), js_null())! }
			'readonly' { assert object.internal_define_own_property(mut vm, first, PropertyDescriptor{writable: false})! }
			'accessor' { object.define_direct_accessor(first, none, none, attribute_configurable) }
			else { panic('unexpected test case') }
		}
		assert !object.has_dense_array_properties()
		assert object.dictionary_properties().element_size == sizeof(OwnProperty)
		last := object.internal_get_own_property(PropertyName.from_number(2))?
		assert last.value?.as_i32() == 3 && last.writable? && last.enumerable? && last.configurable?
		assert array.length == if change == 'sparse' { u32(7) } else { u32(3) }
		original := object.internal_get_own_property(first)?
		if change == 'accessor' {
			assert original.is_accessor_descriptor()
		} else {
			assert original.value?.as_i32() == 1 && original.writable? == (change != 'readonly')
		}
	}
}

fn test_dense_array_growth_in_scratch_keeps_durable_indexed_values() {
	$if prealloc {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		array := ArrayObject.create_from(mut vm, vm.realm(), [Value.from_i32(1)], vm.realm().array_prototype_record())!
		mut object := array.object
		assert object.has_dense_array_properties() && object.properties.cap == 1
		scratch := platform.begin_thread_scratch('dense array extension')
		object.define_direct_property(PropertyName.from_number(1), Value.from_i32(2), dense_array_attributes)
		scratch.finish()
		assert !object.has_dense_array_properties()
		assert object.get(mut vm, PropertyName.from_number(0))!.as_i32() == 1
		assert object.get(mut vm, PropertyName.from_number(1))!.as_i32() == 2
	}
}
