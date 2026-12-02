module libjs

fn test_property_names_canonicalize_only_valid_array_indices() {
	for text, index in {
		'0':          u32(0)
		'3':          u32(3)
		'4294967294': u32(4294967294)
	} {
		key := PropertyName.from_str(text)
		assert key.is_number()
		assert key.equals(PropertyName.from_number(index))
		assert key.str() == text
	}
	for text in ['', '00', '03', '-0', '-1', '+1', '1.0', '1e0', '1 ', ' 1', '4294967295',
		'4294967296', '184467440737095516160', '٣'] {
		assert PropertyName.from_str(text).is_string(), text
	}
	assert PropertyName.from_number(0xffffffff).equals(PropertyName.from_str('4294967295'))
	assert PropertyName.from_utf16(Utf16String.from_units([u16(0xd800)])).is_string()
}

fn test_numeric_and_string_property_names_share_one_live_property() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	assert object.create_data_property(mut vm, PropertyName.from_number(3), Value.from_i32(41)) or {
		panic(err)
	}
	assert object.get(mut vm, PropertyName.from_str('3'))!.as_double() == 41
	object.set(mut vm, PropertyName.from_str('3'), Value.from_i32(42), .yes)!
	assert object.get(mut vm, PropertyName.from_number(3))!.as_double() == 42
	assert object.own_property_keys().len == 1
	assert object.internal_delete(PropertyName.from_str('3'))
	assert !object.has_own_property(PropertyName.from_number(3))
	assert Value.from_f64(-0.0).to_property_key(mut vm)!.equals(PropertyName.from_number(0))
}

fn test_ordinary_own_property_keys_sort_indices_and_preserve_string_symbol_order() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	first_symbol := Symbol.create(utf16_string('first'), .unique)
	second_symbol := Symbol.create(utf16_string('second'), .unique)
	for key in [PropertyName.from_str('b'), PropertyName.from_symbol(first_symbol),
		PropertyName.from_str('10'), PropertyName.from_str('a'),
		PropertyName.from_number(2), PropertyName.from_symbol(second_symbol),
		PropertyName.from_str('01'), PropertyName.from_number(0xffffffff)] {
		assert object.create_data_property(mut vm, key, js_undefined()) or { panic(err) }
	}
	assert object.own_property_keys().map(it.str()) == ['2', '10', 'b', 'a', '01', '4294967295',
		'Symbol(first)', 'Symbol(second)']
	assert object.internal_delete(PropertyName.from_str('b'))
	assert object.create_data_property(mut vm, PropertyName.from_str('b'), js_undefined()) or {
		panic(err)
	}
	assert object.own_property_keys().map(it.str()) == ['2', '10', 'a', '01', '4294967295', 'b',
		'Symbol(first)', 'Symbol(second)']
	assert object.create_data_property(mut vm, PropertyName.from_symbol(Symbol.create_private()),
		js_undefined()) or { panic(err) }
	assert object.own_property_keys().len == 8
}

fn test_environment_reference_names_remain_strings_when_they_resemble_indices() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut environment := DeclarativeEnvironment.create(none)
	name := utf16_string('42')
	environment.create_mutable_binding(mut vm, name, false)!
	environment.initialize_binding(mut vm, name, Value.from_i32(42), .normal)!
	reference := Reference.for_environment(Environment(environment), name, false, none)
	assert reference.name.is_string()
	assert reference.get_value(mut vm)!.as_double() == 42
	reference.put_value(mut vm, Value.from_i32(43))!
	assert reference.get_value(mut vm)!.as_double() == 43
}

fn test_lookup_hashes_use_utf16_code_units_including_unpaired_surrogates() {
	text := utf16_string_from_code_units([u16(0x0061), 0x0000, 0xd83d, 0xde00, 0xd800, 0xffff])
	assert binding_lookup_hash(text) == u64(0x85a553aee9dff864)
	assert property_lookup_hash(PropertyName.from_utf16(text)) == binding_lookup_hash(text)
	assert binding_lookup_hash(Utf16String{}) == u64(14695981039346656037)
}

fn test_compact_property_keys_retain_owned_or_immutable_string_headers_and_empty_identity() {
	assert sizeof(PropertyName) == 16
	assert PropertyName{}.is_string()
	assert PropertyName{}.as_string().is_empty()
	assert PropertyName{}.str() == ''
	assert PropertyName{}.equals(PropertyName.from_str(''))
	assert property_lookup_hash(PropertyName{}) == property_lookup_hash(PropertyName.from_str(''))
	assert !PropertyName{}.is_length_property()
	assert !PropertyName{}.equals(PropertyName.from_number(0))
	mut source := utf16_string('owned')
	key := PropertyName.from_utf16(source)
	source = utf16_string('replacement')
	assert key.str() == 'owned'
	assert key == PropertyName.from_str('owned')
	assert [key, PropertyName.from_number(7)] == [PropertyName.from_str('owned'), PropertyName.from_number(7)]
	assert PropertyName{} == PropertyName.from_str('')
	assert PropertyName.from_number(0) != PropertyName.from_str('')
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	text := vm.create_string_from_str('immutable')
	borrowed := PropertyName.from_primitive_string(text)
	assert voidptr(borrowed.string_value) == voidptr(&text.utf16)
	assert borrowed.str() == 'immutable'
	mut object := Object.create(vm.realm(), none)
	object.define_direct_property(borrowed, Value.from_i32(42), 7)
	for index in 0 .. 2000 { vm.create_fly_string(utf16_string('evict${index}')) }
	assert object.get(mut vm, PropertyName.from_str('immutable'))!.as_double() == 42
	first := vm.binding_property_key(utf16_string('binding'))
	second := vm.binding_property_key(utf16_string('binding'))
	assert voidptr(first.string_value) == voidptr(second.string_value)
	assert first.equals(PropertyName.from_str('binding'))
}

fn compact_key_gc_object(mut vm VM) &Object {
	mut object := Object.create(vm.realm(), none)
	text := &PrimitiveString{utf16: utf16_string('key retained only by its object')}
	object.define_direct_property(PropertyName.from_primitive_string(text), Value.from_i32(42), 7)
	return object
}

fn test_compact_property_key_keeps_string_storage_alive_across_collection() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	object := compact_key_gc_object(mut vm)
	for _ in 0 .. 5 { gc_collect() }
	assert object.get(mut vm, PropertyName.from_str('key retained only by its object'))!.as_double() == 42
	assert object.own_property_keys()[0].str() == 'key retained only by its object'
}
