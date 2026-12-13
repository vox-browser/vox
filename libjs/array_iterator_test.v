module libjs

@[heap]
struct ArrayIteratorTestState {
mut:
	events []string
	length Value = Value.from_i32(2)
	nested bool
}

fn test_intrinsic_values_acquisition_keeps_live_iterator_and_next_getters() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	method := realm.array_prototype_values
	mut prototype := realm.array_iterator_prototype?
	original_next := prototype.get(mut vm, iterator_next_key)!
	mut state := &ArrayIteratorTestState{}
	prototype.define_native_accessor(mut vm, realm, iterator_next_key,
		fn [mut state, original_next] (mut vm VM) !Value {
			assert vm.this_value().as_object().exotic_slots.array_iterator != none
			state.events << 'get next'
			return original_next
		}, unsafe { nil }, attribute_configurable, realm.function_prototype)
	array := ArrayObject.create_from(mut vm, realm, [Value.from_i32(42)], realm.array_prototype_record())!
	mut object := array.object
	object.define_native_accessor(mut vm, realm,
		PropertyName.from_symbol(vm.well_known_symbol_iterator()), fn [mut state, method, object] (mut vm VM) !Value {
			assert voidptr(vm.this_value().as_object()) == voidptr(object)
			state.events << 'get iterator'
			return method
		}, unsafe { nil }, attribute_configurable, realm.function_prototype)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut record := get_iterator_sync_value(mut vm, Value.from_object(object))!
	assert state.events == ['get iterator', 'get next']
	prototype.define_direct_property(iterator_next_key, js_undefined(), 7)
	assert iterator_step_value(mut vm, mut record)!.value == Value.from_i32(42)
	assert iterator_step_value(mut vm, mut record)!.done
	assert state.events == ['get iterator', 'get next']
	activity := vm.diagnose_native_code(false)!
	assert activity.direct_array_iterator_acquisitions == if direct_array_iterator_acquisition { u64(1) } else { u64(0) }
}

fn test_intrinsic_values_acquisition_preserves_primitive_and_foreign_realm_calls() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	foreign := vm.realm()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	array := ArrayObject.create_from(mut vm, realm, [Value.from_i32(42)], realm.array_prototype_record())!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut record := get_iterator_from_method(mut vm, Value.from_object(array.object),
		foreign.array_prototype_values)!
	assert voidptr(record.iterator.prototype?) == voidptr(foreign.array_iterator_prototype?)
	assert iterator_step_value(mut vm, mut record)!.value == Value.from_i32(42)
	text := Value.from_string(vm.create_string(utf16_string('xy')))
	mut characters := get_iterator_from_method(mut vm, text, realm.array_prototype_values)!
	assert iterator_step_value(mut vm, mut characters)!.value.as_string().str() == 'x'
	assert iterator_step_value(mut vm, mut characters)!.value.as_string().str() == 'y'
	assert iterator_step_value(mut vm, mut characters)!.done
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_ + frame_size_in_bytes(0) - 1
	if _ := get_iterator_from_method(mut vm, Value.from_object(array.object), realm.array_prototype_values) {
		assert false, 'Iterator acquisition must respect the exhausted call stack'
	} else {
		assert is_throw_completion(err)
		assert thrown_value(err).as_object().error_message()?.str() == 'Call stack size limit exceeded'
	}
	stack.limit = limit
	assert vm.interpreter_stack().depth() == 0
	assert vm.diagnose_native_code(false)!.direct_array_iterator_acquisitions == 0
}

fn test_internal_array_step_keeps_the_captured_native_frame() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parent := vm.realm().object_prototype_record()
	mut prototype := ArrayIteratorPrototype.create(mut vm, vm.realm(), parent, parent, parent).object
	key := PropertyName.from_str('next')
	next := prototype.get(mut vm, key)!
	identity := function_object_identity(next.as_function())
	mut target := Object.create(vm.realm(), parent)
	target.define_direct_property(PropertyName.from_str('length'), Value.from_i32(1), 7)
	mut state := &ArrayIteratorTestState{}
	target.define_native_accessor(mut vm, vm.realm(), PropertyName.from_number(0),
		fn [mut state, identity] (mut vm VM) !Value {
			frames := vm.execution_contexts_top_to_bottom()
			function := frames[1].function or { panic('Missing iterator call frame') }
			assert function_object_identity(function) == identity
			state.events << 'element'
			return Value.from_i32(42)
		}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
	iterator := ArrayIterator.create(vm.realm(), Value.from_object(target), .value, prototype)
	mut record := get_iterator_direct(mut vm, iterator.object)!
	prototype.define_direct_property(key, js_undefined(), 7)
	step := iterator_step(mut vm, mut record)!
	assert !step.done && step.result.value.value.is_undefined()
	assert state.events == ['element'] && iterator.index == 1
	assert iterator_step_value(mut vm, mut record)!.done && record.done
	assert vm.interpreter_stack().depth() == 0
}

fn test_array_iterators_yield_sparse_inherited_values_and_real_entry_arrays() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut parent := Object.create(vm.realm(), none)
	parent.define_direct_property(PropertyName.from_number(1), Value.from_i32(17), 7)
	prototype := ArrayIteratorPrototype.create(mut vm, vm.realm(), parent, parent, parent)
	array := ArrayObject.create(mut vm, vm.realm(), 3, parent)!
	mut object := array.object
	assert object.create_data_property(mut vm, PropertyName.from_number(0), Value.from_i32(42))!
	for kind in [PropertyKind.key, .value, .key_and_value] {
		iterator := ArrayIterator.create(vm.realm(), Value.from_object(object), kind, prototype.object)
		assert iterator.object.own_property_keys().len == 0
		assert voidptr(iterator.object.prototype?) == voidptr(prototype.object)
		mut record := get_iterator_direct(mut vm, iterator.object)!
		values := iterator_to_list(mut vm, mut record)!
		assert values.len == 3 && record.done && iterator.array.is_undefined()
		for index, value in values {
			element := [Value.from_i32(42), Value.from_i32(17), js_undefined()][index]
			match kind {
				.key { assert value.as_double() == f64(index) }
				.value { assert value == element }
				.key_and_value {
					pair := value.as_object()
					assert pair.array_object?.length == 2
					assert voidptr(pair.prototype?) == voidptr(parent)
					assert create_list_from_array_like(mut vm, value, unsafe { nil })! == [Value.from_i32(index), element]
				}
			}
		}
	}
}

fn test_packed_array_iterator_reads_live_elements_and_observes_trailing_holes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut parent := Object.create(vm.realm(), none)
	mut state := &ArrayIteratorTestState{}
	parent.define_native_accessor(mut vm, vm.realm(), PropertyName.from_number(2),
		fn [mut state] (mut vm VM) !Value {
			state.events << 'inherited'
			return Value.from_i32(17)
		}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
	mut array := ArrayObject.create_from(mut vm, vm.realm(), [Value.from_i32(5), Value.from_i32(6)], parent)!
	mut object := array.object
	assert object.has_dense_array_properties()
	mut iterator := ArrayIterator.create(vm.realm(), Value.from_object(object), .value, parent)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	assert iterator.next(mut vm, parent)!.value == Value.from_i32(5)
	assert object.create_data_property(mut vm, PropertyName.from_number(1), js_undefined())!
	assert array.set_length(mut vm, PropertyDescriptor{value: Value.from_i32(4)})!
	yielded := iterator.next(mut vm, parent)!
	assert !yielded.done && yielded.value.is_undefined()
	assert object.has_dense_array_properties()
	assert iterator.next(mut vm, parent)!.value == Value.from_i32(17)
	assert state.events == ['inherited']
	assert array.set_length(mut vm, PropertyDescriptor{value: Value.from_i32(3)})!
	assert iterator.next(mut vm, parent)!.done && iterator.array.is_undefined()
	assert iterator.index == 3
	activity := vm.diagnose_native_code(false)!
	assert activity.packed_array_iterator_steps == if direct_iterator_value_steps { u64(2) } else { u64(0) }
}

fn test_packed_iterator_records_keep_the_cached_next_and_frame_for_holes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut parent := Object.create(vm.realm(), none)
	mut prototype := ArrayIteratorPrototype.create(mut vm, vm.realm(), parent, parent, parent).object
	identity := function_object_identity(prototype.get(mut vm, iterator_next_key)!.as_function())
	mut state := &ArrayIteratorTestState{}
	parent.define_native_accessor(mut vm, vm.realm(), PropertyName.from_number(2),
		fn [mut state, identity] (mut vm VM) !Value {
			frames := vm.execution_contexts_top_to_bottom()
			function := frames[1].function or { panic('Missing iterator call frame') }
			assert function_object_identity(function) == identity
			state.events << 'inherited'
			return Value.from_i32(17)
		}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
	mut array := ArrayObject.create_from(mut vm, vm.realm(), [js_undefined(), Value.from_i32(5)], parent)!
	mut object := array.object
	iterator := ArrayIterator.create(vm.realm(), Value.from_object(object), .value, prototype)
	mut record := get_iterator_direct(mut vm, iterator.object)!
	assert record.packed_array_next == packed_array_iterator_without_frame
	finished := create_iterator_result_object(vm.realm(), js_undefined(), true, parent)
	custom := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn [finished] (mut vm VM) !Value { return Value.from_object(finished) }, 0, iterator_next_key, none)
	prototype.define_direct_property(iterator_next_key, Value.from_object(custom.object), 7)
	mut replacement_record := get_iterator_direct(mut vm, iterator.object)!
	assert !replacement_record.packed_array_next
	assert iterator_step_value(mut vm, mut replacement_record)!.done
	assert iterator.index == 0
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	first := iterator_step_value(mut vm, mut record)!
	assert !first.done && first.value.is_undefined()
	assert object.create_data_property(mut vm, PropertyName.from_number(1), Value.from_i32(9))!
	assert array.set_length(mut vm, PropertyDescriptor{value: Value.from_i32(3)})!
	assert iterator_step_value(mut vm, mut record)!.value == Value.from_i32(9)
	assert iterator_step_value(mut vm, mut record)!.value == Value.from_i32(17)
	assert state.events == ['inherited']
	assert iterator_step_value(mut vm, mut record)!.done
	assert record.done && iterator.array.is_undefined() && iterator.index == 3
	assert vm.interpreter_stack().depth() == 0
	activity := vm.diagnose_native_code(false)!
	assert activity.packed_array_iterator_frame_elisions == if packed_array_iterator_without_frame { u64(3) } else { u64(0) }
}

fn test_packed_iterator_record_preserves_call_stack_exhaustion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parent := vm.realm().object_prototype_record()
	prototype := ArrayIteratorPrototype.create(mut vm, vm.realm(), parent, parent, parent)
	array := ArrayObject.create_from(mut vm, vm.realm(), [Value.from_i32(5)], parent)!
	iterator := ArrayIterator.create(vm.realm(), Value.from_object(array.object), .value, prototype.object)
	mut record := get_iterator_direct(mut vm, iterator.object)!
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_ + frame_size_in_bytes(0) - 1
	if _ := iterator_step_value(mut vm, mut record) {
		assert false, 'A packed iterator must respect the exhausted call stack'
	} else {
		assert is_throw_completion(err)
		assert thrown_value(err).as_object().error_message()?.str() == 'Call stack size limit exceeded'
	}
	stack.limit = limit
	assert record.done && iterator.index == 0 && !iterator.array.is_undefined()
	assert iterator_step_value(mut vm, mut record)!.value == Value.from_i32(5)
	assert iterator.index == 1 && vm.interpreter_stack().depth() == 0
}

fn test_array_iterator_length_is_live_and_exhaustion_releases_target_permanently() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parent := Object.create(vm.realm(), none)
	mut state := &ArrayIteratorTestState{}
	mut target := Object.create(vm.realm(), none)
	target.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('length'),
		fn [mut state] (mut vm VM) !Value {
		state.events << 'length'
		return state.length
	}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
	// Key iterators must never read an indexed property.
	target.define_native_accessor(mut vm, vm.realm(), PropertyName.from_number(0),
		fn (mut vm VM) !Value { return throw_completion(Value.from_i32(17)) },
		unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
	mut iterator := ArrayIterator.create(vm.realm(), Value.from_object(target), .key, parent)
	assert iterator.next(mut vm, parent)!.value.as_double() == 0
	state.length = Value.from_i32(3)
	assert iterator.next(mut vm, parent)!.value.as_double() == 1
	state.length = Value.from_i32(1)
	assert iterator.next(mut vm, parent)!.done
	assert iterator.array.is_undefined() && iterator.index == 2
	state.length = Value.from_i32(99)
	assert iterator.next(mut vm, parent)!.done
	assert state.events == ['length', 'length', 'length']
}

fn test_array_iterator_throws_before_or_after_index_increment_at_the_source_boundary() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	parent := Object.create(vm.realm(), none)
	for mode in ['length throws', 'length conversion throws', 'element throws'] {
		mut state := &ArrayIteratorTestState{}
		mut length := Object.create(vm.realm(), none)
		length.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('valueOf'),
			fn (mut vm VM) !Value { return throw_completion(Value.from_i32(9)) },
			unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
		mut target := Object.create(vm.realm(), none)
		target.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('length'),
			fn [mut state, mode, length] (mut vm VM) !Value {
			state.events << 'length'
			if mode == 'length throws' { return throw_completion(Value.from_i32(17)) }
			if mode == 'length conversion throws' { return Value.from_object(length) }
			return Value.from_i32(2)
		}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
		target.define_native_accessor(mut vm, vm.realm(), PropertyName.from_number(0),
			fn [mut state] (mut vm VM) !Value {
			state.events << 'element'
			return throw_completion(Value.from_i32(42))
		}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
		mut iterator := ArrayIterator.create(vm.realm(), Value.from_object(target), .value, parent)
		if _ := iterator.next(mut vm, parent) { assert false } else {
			assert thrown_value(err).as_double() == match mode {
				'length throws' { 17 }
				'length conversion throws' { 9 }
				else { 42 }
			}
		}
		assert iterator.index == if mode == 'element throws' { u64(1) } else { u64(0) }
		assert !iterator.array.is_undefined()
		assert state.events == if mode == 'element throws' { ['length', 'element'] } else { ['length'] }
		assert vm.running_execution_context() == base && vm.interpreter_stack().depth() == 0
	}
}

fn test_array_iterator_preserves_saved_index_across_reentrant_length_access() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parent := Object.create(vm.realm(), none)
	mut state := &ArrayIteratorTestState{}
	mut target := Object.create(vm.realm(), none)
	mut iterator := ArrayIterator.create(vm.realm(), Value.from_object(target), .key, parent)
	target.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('length'),
		fn [mut state, mut iterator, parent] (mut vm VM) !Value {
		if !state.nested {
			state.nested = true
			assert iterator.next(mut vm, parent)!.value.as_double() == 0
		}
		return Value.from_i32(3)
	}, unsafe { nil }, attribute_configurable, vm.realm().function_prototype)
	assert iterator.next(mut vm, parent)!.value.as_double() == 0
	assert iterator.index == 2
	assert iterator.next(mut vm, parent)!.value.as_double() == 2
	assert iterator.next(mut vm, parent)!.done
}

fn test_array_iterator_keeps_large_numeric_indices_and_decimal_element_keys() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	parent := Object.create(vm.realm(), none)
	mut target := Object.create(vm.realm(), none)
	target.define_direct_property(PropertyName.from_str('length'), Value.from_f64(9007199254740991), 7)
	for index in [u64(2147483647), 2147483648, 4294967295, 4294967296, 9007199254740990] {
		target.define_direct_property(PropertyName.from_str(index.str()), Value.from_i32(42), 7)
		for kind in [PropertyKind.key, .value, .key_and_value] {
			mut iterator := ArrayIterator.create(vm.realm(), Value.from_object(target), kind, parent)
			iterator.index = index
			result := iterator.next(mut vm, parent)!
			assert !result.done && iterator.index == index + 1
			match kind {
				.key { assert result.value.as_double() == f64(index) }
				.value { assert result.value.as_double() == 42 }
				.key_and_value {
					assert create_list_from_array_like(mut vm, result.value, unsafe { nil })! == [Value.from_f64(f64(index)), Value.from_i32(42)]
				}
			}
		}
	}
}

fn test_array_iterator_prototype_brand_descriptors_and_compiled_next_calls() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	parent := Object.create(vm.realm(), none)
	prototype := ArrayIteratorPrototype.create(mut vm, vm.realm(), parent, parent, parent)
	assert prototype.object.own_property_keys().map(it.str()) == ['next', 'Symbol(Symbol.toStringTag)']
	method_descriptor := prototype.object.internal_get_own_property(PropertyName.from_str('next'))?
	assert method_descriptor.writable? && method_descriptor.configurable? && !method_descriptor.enumerable?
	method := method_descriptor.value?
	assert method.as_object().get(mut vm, PropertyName.from_str('name'))!.as_string().str() == 'next'
	assert method.as_object().get(mut vm, PropertyName.from_str('length'))!.as_double() == 0
	tag := prototype.object.internal_get_own_property(PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()))?
	assert tag.configurable? && !tag.writable? && !tag.enumerable?
	assert tag.value?.as_string().str() == 'Array Iterator'
	mut fake := Object.create(vm.realm(), prototype.object)
	fake.class_name = 'ArrayIterator'
	for receiver in [js_undefined(), Value.from_i32(1), Value.from_object(fake),
		Value.from_object(prototype.object)] {
		if _ := call(mut vm, method, receiver, []Value{}) { assert false } else {
			assert thrown_value(err).as_object().error_kind()? == .type_error
		}
	}
	array := ArrayObject.create_from(mut vm, vm.realm(), [Value.from_i32(42)], parent)!
	iterator := ArrayIterator.create(vm.realm(), Value.from_object(array.object), .value, prototype.object)
	mut global := vm.realm().global_object_record()
	global.define_direct_property(PropertyName.from_str('iterator'), Value.from_object(iterator.object), 7)
	mut script := Script.parse('iterator.next().value;', vm.realm(), 'array-iterator.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 42
	mut done_script := Script.parse('iterator.next().done;', vm.realm(), 'array-iterator-done.js', unsafe { nil })!
	assert vm.run(mut done_script)!.as_bool()
	assert vm.running_execution_context() == base && vm.interpreter_stack().depth() == 0
}
