module libjs

import platform

fn test_ordinary_literals_share_metadata_and_keep_packed_values_separate() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function point(x,y){return {x:x,y:y}};[point(2,3),point(4,5),{y:5,x:4}]',
		vm.realm(), 'shapes.js', unsafe { nil })!
	points := vm.run(mut script)!.as_object()
	mut first := points.get(mut vm, PropertyName.from_number(0))!.as_object()
	second := points.get(mut vm, PropertyName.from_number(1))!.as_object()
	reordered := points.get(mut vm, PropertyName.from_number(2))!.as_object()
	shape := voidptr(first.property_shape)
	assert shape != unsafe { nil }
	assert shape == voidptr(second.property_shape) && shape != voidptr(reordered.property_shape)
	assert first.shaped_values().element_size == 8 && second.shaped_values().element_size == 8
	assert first.properties.data != second.properties.data

	x := PropertyName.from_str('x')
	first.set(mut vm, x, Value.from_i32(42), .yes)!
	assert voidptr(first.property_shape) == shape
	assert first.get(mut vm, x)!.as_i32() == 42 && second.get(mut vm, x)!.as_i32() == 4
	assert first.internal_delete(x)
	assert first.property_shape == unsafe { nil } && voidptr(second.property_shape) == shape
	first.define_direct_property(x, Value.from_i32(7), 7)
	assert first.own_property_keys().map(it.str()) == ['y', 'x']
	assert second.own_property_keys().map(it.str()) == ['x', 'y']
}

fn test_shapes_track_attributes_and_symbols_without_sharing_accessors() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	key := PropertyName.from_symbol(Symbol.create(utf16_string('same description'), .unique))
	other_key := PropertyName.from_symbol(Symbol.create(utf16_string('same description'), .unique))
	mut first := Object.create(realm, none)
	mut second := Object.create(realm, none)
	mut other := Object.create(realm, none)
	mut fixed := Object.create(realm, none)
	first.define_direct_property(key, Value.from_i32(1), 7)
	second.define_direct_property(key, Value.from_i32(2), 7)
	other.define_direct_property(other_key, Value.from_i32(3), 7)
	fixed.define_direct_property(key, Value.from_i32(4), 0)
	assert voidptr(first.property_shape) == voidptr(second.property_shape)
	assert voidptr(other.property_shape) != voidptr(first.property_shape)
	assert voidptr(fixed.property_shape) != voidptr(first.property_shape)
	assert !fixed.internal_delete(key)
	assert other.get(mut vm, key)!.is_undefined()

	getter := PropertyName.from_str('answer')
	first.define_direct_accessor(getter, none, none, attribute_configurable)
	second.define_direct_accessor(getter, none, none, attribute_configurable)
	assert first.property_shape != unsafe { nil }
	assert voidptr(first.property_shape) == voidptr(second.property_shape)
	assert first.stored_own_value(1).cell() != second.stored_own_value(1).cell()
	first.define_direct_property(getter, Value.from_i32(42), 7)
	assert first.get(mut vm, getter)!.as_i32() == 42
	assert second.get(mut vm, getter)!.is_undefined()
	assert (second.internal_get_own_property(getter) or { panic('missing getter') }).is_accessor_descriptor()
	mut direct := Object.create(realm, none)
	direct.define_direct_property(key, Value.from_i32(5), 7)
	direct.define_direct_property(getter, Value.from_i32(6), 7)
	assert voidptr(first.property_shape) == voidptr(direct.property_shape)
}

fn test_full_shapes_reuse_descriptor_layouts_and_track_the_last_enumerable_name() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	symbol := PropertyName.from_symbol(Symbol.create(utf16_string('marker'), .unique))
	first_name := PropertyName.from_str('visible')
	last_name := PropertyName.from_str('finalRésumé')
	mut keys := [symbol, first_name]
	for index in 2 .. shape_property_limit - 1 {
		keys << PropertyName.from_number(u32(index))
	}
	keys << last_name
	mut changed := Object.create(realm, none)
	mut direct := Object.create(realm, none)
	for index, key in keys {
		changed.define_direct_property(key, Value.from_i32(1), if index < 2 { u8(7) } else { attribute_configurable })
		if index == shape_property_limit - 1 {
			direct.define_direct_accessor(key, none, none, attribute_configurable)
		} else {
			direct.define_direct_property(key, Value.from_i32(2), if index == 0 { u8(7) } else { attribute_configurable })
		}
	}
	original := changed.property_shape
	assert original != unsafe { nil }
	assert !borrow_for_in_shape_keys || original.has_enumerable_names
	changed.define_direct_accessor(last_name, none, none, attribute_configurable)
	assert !borrow_for_in_shape_keys || changed.property_shape.has_enumerable_names
	changed.define_direct_property(first_name, Value.from_i32(3), attribute_configurable)
	assert changed.property_shape != unsafe { nil }
	assert voidptr(changed.property_shape) == voidptr(direct.property_shape)
	assert !borrow_for_in_shape_keys || !changed.property_shape.has_enumerable_names
	assert !borrow_for_in_shape_keys || original.has_enumerable_names
	assert changed.get(mut vm, first_name)!.as_i32() == 3
	assert direct.get(mut vm, first_name)!.as_i32() == 2
	assert changed.get(mut vm, last_name)!.is_undefined()
	changed.define_direct_property(PropertyName.from_number(5), Value.from_i32(4), 7)
	assert !borrow_for_in_shape_keys || changed.property_shape.has_enumerable_names
}

fn test_shape_dictionary_fallback_keeps_indexed_and_large_objects_working() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	for index in 0 .. shape_property_limit + 1 {
		object.define_direct_property(PropertyName.from_number(u32(index)), Value.from_i32(i32(index)), 7)
	}
	assert object.property_shape == unsafe { nil }
	assert object.enable_indexed_properties()
	assert object.get(mut vm, PropertyName.from_number(0))!.as_i32() == 0
	assert object.get(mut vm, PropertyName.from_number(u32(shape_property_limit)))!.as_i32() == shape_property_limit
	assert object.internal_delete(PropertyName.from_number(0))
	assert object.own_property_keys().first().number == 1

	mut formerly_shaped := Object.create(vm.realm(), none)
	named := PropertyName.from_str('named')
	formerly_shaped.define_direct_property(named, Value.from_i32(17), 7)
	assert formerly_shaped.property_shape != unsafe { nil }
	assert formerly_shaped.enable_indexed_properties()
	assert formerly_shaped.property_shape == unsafe { nil }
	assert formerly_shaped.get(mut vm, named)!.as_i32() == 17
}

fn test_string_key_scan_reads_current_shape_and_dictionary_records() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	first := PropertyName.from_str('résumé')
	second := PropertyName.from_str('témoin')
	empty := PropertyName.from_str('')
	symbol := PropertyName.from_symbol(Symbol.create(utf16_string('résumé'), .unique))
	for key in [first, symbol, empty, second] {
		object.define_direct_property(key, Value.from_i32(42), 7)
	}
	assert object.property_shape != unsafe { nil }
	assert object.find_own_string_property(PropertyName.from_str('résumé').string_value) == 0
	assert object.find_own_string_property(empty.string_value) == 2
	assert object.find_own_string_property(unsafe { nil }) == 2
	assert object.find_own_string_property(PropertyName.from_str('résumè').string_value) == -1
	assert object.internal_delete(first)
	assert object.property_shape == unsafe { nil }
	assert object.find_own_string_property(first.string_value) == -1
	assert object.find_own_string_property(empty.string_value) == 1
	assert object.find_own_string_property(second.string_value) == 2
	object.define_direct_property(first, Value.from_i32(7), 7)
	assert object.find_own_string_property(first.string_value) == 3
}

fn test_shaped_string_filter_preserves_collisions_prototypes_and_shape_transitions() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	mut parent := Object.create(realm, none)
	mut first := Object.create(realm, parent)
	mut sibling := Object.create(realm, parent)
	owned := PropertyName.from_str('abcd')
	collision := PropertyName.from_str('abed')
	inherited := PropertyName.from_str('inheritedMarker')
	for key in [owned, PropertyName.from_str(''), PropertyName.from_str('Ω'),
		PropertyName.from_utf16(utf16_string_from_code_units([u16(0xd800), 0]))] {
		first.define_direct_property(key, Value.from_i32(7), 7)
		sibling.define_direct_property(key, Value.from_i32(7), 7)
	}
	parent.define_direct_property(inherited, Value.from_i32(42), 7)
	assert voidptr(first.property_shape) == voidptr(sibling.property_shape)
	assert shaped_string_key_bit(owned.string_value) == shaped_string_key_bit(collision.string_value)
	if filter_shaped_string_lookups {
		assert first.property_shape.string_key_filter & shaped_string_key_bit(inherited.string_value) == 0
	}
	assert first.find_own_string_property(collision.string_value) == -1
	assert first.get(mut vm, owned)!.as_i32() == 7
	assert first.get(mut vm, inherited)!.as_i32() == 42
	first.define_direct_property(owned, Value.from_i32(11), attribute_configurable)
	first.define_direct_property(inherited, Value.from_i32(9), 7)
	assert first.get(mut vm, owned)!.as_i32() == 11
	assert first.get(mut vm, inherited)!.as_i32() == 9
	assert sibling.get(mut vm, inherited)!.as_i32() == 42
	assert first.internal_delete(inherited)
	assert first.get(mut vm, inherited)!.as_i32() == 42
}

fn test_shaped_string_positions_preserve_older_collisions_and_shared_prefixes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut parent := Object.create(vm.realm(), none)
	mut first := Object.create(vm.realm(), parent)
	mut sibling := Object.create(vm.realm(), parent)
	older := PropertyName.from_str('abcd')
	newer := PropertyName.from_str('abed')
	inherited := PropertyName.from_str('abfd')
	assert shaped_string_key_bucket(older.string_value) == shaped_string_key_bucket(newer.string_value)
	assert shaped_string_key_bucket(newer.string_value) == shaped_string_key_bucket(inherited.string_value)
	parent.define_direct_property(inherited, Value.from_i32(99), 7)

	mut prefix := [
		older,
		PropertyName.from_str(''),
		PropertyName.from_utf16(utf16_string_from_code_units([u16(0xdc00), 0])),
	]
	for index in 0 .. 12 { prefix << PropertyName.from_str('member_${index}') }
	for index, key in prefix {
		first.define_direct_property(key, Value.from_i32(i32(index)), 7)
		sibling.define_direct_property(key, Value.from_i32(i32(index + 100)), 7)
	}
	assert voidptr(first.property_shape) == voidptr(sibling.property_shape)

	first.define_direct_property(newer, Value.from_i32(15), 7)
	assert first.property_shape != unsafe { nil }
	assert first.properties.len == shape_property_limit
	assert first.find_own_property(newer) == 15
	assert sibling.find_own_property(newer) == -1
	assert first.find_own_property(older) == 0
	assert first.find_own_property(PropertyName{}) == 1
	assert first.get(mut vm, inherited)!.as_i32() == 99
	assert first.find_own_property(inherited) == -1
	for index, key in prefix {
		assert first.get(mut vm, key)!.as_i32() == index
		assert sibling.get(mut vm, key)!.as_i32() == index + 100
	}
	if filter_shaped_string_lookups && index_shaped_string_lookups {
		assert first.property_lookup_hints() == none
		assert sibling.property_lookup_hints() == none
	}

	first.define_direct_property(newer, Value.from_i32(47), attribute_configurable)
	assert first.get(mut vm, newer)!.as_i32() == 47
	assert first.get(mut vm, older)!.as_i32() == 0
	assert first.internal_delete(older)
	assert first.property_shape == unsafe { nil }
	assert first.find_own_property(older) == -1
	assert first.get(mut vm, newer)!.as_i32() == 47
	assert sibling.get(mut vm, older)!.as_i32() == 100
}

fn test_scratch_mutation_does_not_move_durable_property_storage_into_scratch() {
	$if prealloc {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		realm := vm.realm()
		mut durable := Object.create(realm, none)
		first := PropertyName.from_str('first')
		second := PropertyName.from_str('second')
		durable.define_direct_property(first, Value.from_i32(1), 7)
		assert durable.property_shape != unsafe { nil }
		scratch := platform.begin_thread_scratch('shape dictionary conversion')
		mut temporary := Object.create(realm, none)
		temporary.define_direct_property(first, Value.from_i32(3), 7)
		assert temporary.property_shape == unsafe { nil }
		durable.define_direct_property(second, Value.from_i32(2), 7)
		scratch.finish()
		assert durable.property_shape == unsafe { nil }
		assert durable.get(mut vm, first)!.as_i32() == 1
		assert durable.get(mut vm, second)!.as_i32() == 2
	}
}

fn test_shape_cache_owner_tracks_the_persistent_allocation_target() {
	$if prealloc {
		mut retained := platform.new_retained_arena('shape allocation owner')
		mut scope := retained.enter()
		persistent := platform.enter_persistent()
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		realm := vm.realm()
		mut durable := Object.create(realm, none)
		key := PropertyName.from_str('answer')
		durable.define_direct_property(key, Value.from_i32(42), 7)
		assert durable.property_shape != unsafe { nil }
		platform.leave_persistent(persistent)

		mut local := Object.create(realm, none)
		local.define_direct_property(key, Value.from_i32(3), 7)
		assert local.property_shape == unsafe { nil }
		scope.finish()
		retained.release()
		assert durable.get(mut vm, key)!.as_i32() == 42
	}
}

fn test_added_keys_share_a_metadata_buffer_until_layouts_branch() {
	if copy_shape_metadata { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('[{a:1,b:2,c:3},{a:1,b:2,d:4},{a:1,b:2,c:3,e:5}]', vm.realm(), 'branches.js', unsafe { nil })!
	objects := vm.run(mut script)!.as_object()
	abc := objects.get(mut vm, PropertyName.from_number(0))!.as_object()
	abd := objects.get(mut vm, PropertyName.from_number(1))!.as_object()
	abce := objects.get(mut vm, PropertyName.from_number(2))!.as_object()
	// {a,b,c} extended {a,b}'s buffer; {a,b,d} branched and copied it.
	assert abc.property_shape.metadata.data != abd.property_shape.metadata.data
	assert abce.property_shape.metadata.data == abc.property_shape.metadata.data
	assert abc.own_property_keys().map(it.str()) == ['a', 'b', 'c']
	assert abd.own_property_keys().map(it.str()) == ['a', 'b', 'd']
	assert abce.own_property_keys().map(it.str()) == ['a', 'b', 'c', 'e']
	assert abd.get(mut vm, PropertyName.from_str('d'))!.as_i32() == 4
	assert abd.get(mut vm, PropertyName.from_str('c'))!.is_undefined()
	assert abce.get(mut vm, PropertyName.from_str('e'))!.as_i32() == 5
}

fn test_append_hint_keeps_branched_and_reconfigured_shapes_distinct() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut first := Object.create(vm.realm(), none)
	mut second := Object.create(vm.realm(), none)
	mut branch := Object.create(vm.realm(), none)
	prefix := PropertyName.from_str('prefix')
	first.define_direct_property(prefix, Value.from_i32(1), 7)
	second.define_direct_property(prefix, Value.from_i32(1), 7)
	branch.define_direct_property(prefix, Value.from_i32(1), 7)
	parent := first.property_shape
	assert parent != unsafe { nil }
	first.define_direct_property(PropertyName.from_str('child'), Value.from_i32(2), 0)
	branch.define_direct_property(PropertyName.from_str('child'), Value.from_i32(3), 7)
	assert voidptr(first.property_shape) != voidptr(branch.property_shape)
	if reuse_shape_append && reuse_two_shape_appends {
		assert parent.previous_append.cell() == voidptr(first.property_shape)
	}
	second.define_direct_property(PropertyName.from_str('child'), Value.from_i32(4), 0)
	assert voidptr(first.property_shape) == voidptr(second.property_shape)
	assert first.get(mut vm, PropertyName.from_str('child'))!.as_i32() == 2
	assert second.get(mut vm, PropertyName.from_str('child'))!.as_i32() == 4
	assert branch.get(mut vm, PropertyName.from_str('child'))!.as_i32() == 3
	if reuse_shape_append {
		assert parent.last_append.cell() == voidptr(second.property_shape)
		if reuse_two_shape_appends {
			assert parent.previous_append.cell() == voidptr(branch.property_shape)
		}
	} else {
		assert parent.last_append.cell() == unsafe { nil }
	}

	for attributes in [u8(7), 0, 7, 0] {
		mut object := Object.create(vm.realm(), none)
		object.define_direct_property(prefix, Value.from_i32(1), 7)
		object.define_direct_property(PropertyName.from_str('child'), Value.from_i32(42), attributes)
		expected := if attributes == 0 { first.property_shape } else { branch.property_shape }
		assert voidptr(object.property_shape) == voidptr(expected)
		assert object.get(mut vm, PropertyName.from_str('child'))!.as_i32() == 42
		if reuse_shape_append && reuse_two_shape_appends {
			assert parent.last_append.cell() == voidptr(expected)
		}
	}
	mut third := Object.create(vm.realm(), none)
	third.define_direct_property(prefix, Value.from_i32(1), 7)
	third.define_direct_property(PropertyName.from_str('third'), Value.from_i32(3), 7)
	assert third.own_property_keys().map(it.str()) == ['prefix', 'third']
	assert third.get(mut vm, PropertyName.from_str('child'))!.is_undefined()
	assert parent.many_appends == (reuse_shape_append && reuse_two_shape_appends)
	assert parent.previous_append.cell() == unsafe { nil }
}

fn test_many_distinct_layouts_keep_shapes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('for(var k=0;k<1500;k++){var o={};o["p"+k]=1;o.q=2}({x:1,y:2})', vm.realm(), 'layouts.js', unsafe { nil })!
	object := vm.run(mut script)!.as_object()
	assert (object.property_shape != unsafe { nil }) == (shape_transition_limit > 3002)
}
