module libjs

import os

const keep_dictionary_arrays = os.getenv('VOX_LIBJS_KEEP_DICTIONARY_ARRAYS') != ''
const pack_array_records = os.getenv('VOX_LIBJS_PACK_ARRAY_RECORDS') != '0'
const dense_array_attributes = attribute_writable | attribute_enumerable | attribute_configurable

// Runtime/Array.{h,cpp}: ArrayCreate, CreateArrayFromList and the array exotic
// property methods. Default contiguous indices use packed values. A separate
// length preserves trailing holes without reserving slots for them.
@[heap]
pub struct ArrayObject {
pub:
	object &Object
	realm  &Realm
pub mut:
	length          u32
	length_writable bool = true
	// Upper bound on own properties that are not array indices (names,
	// symbols, 2^32-1); see array_element_lookup.v.
	named_properties u32
}

@[heap]
struct ArrayObjectStorage {
mut:
	object Object
	array  ArrayObject
}

// The array and its object always reference each other. Keep the object at
// the start so JavaScript Values retain the allocation by its base address.
fn allocate_array_object(realm &Realm, length u32, prototype &Object) &ArrayObject {
	if pack_array_records {
		bytes := object_allocation_size(int(sizeof(ArrayObjectStorage)))
		mut storage := unsafe { &ArrayObjectStorage(vcalloc(bytes)) }
		mut object := &storage.object
		object.initialize(realm, prototype)
		object.function_slots = empty_function_slots
		storage.array = ArrayObject{object: object, realm: realm, length: length}
		return &storage.array
	}
	return &ArrayObject{object: Object.create(realm, prototype), realm: realm, length: length}
}

pub fn ArrayObject.create(mut vm VM, realm &Realm, length u64, prototype &Object) !&ArrayObject {
	if length > 0xffffffff { return vm.throw_error_type(.range_error, .invalid_length, 'array') }
	array := allocate_array_object(realm, u32(length), prototype)
	mut object := array.object
	if !keep_dictionary_arrays && object.property_shape != unsafe { nil } {
		object.property_shape = realm.dense_array_property_shape
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.packed_arrays_created++ }
		}
	} else {
		object.use_dictionary_properties(0)
	}
	object.class_name = 'Array'
	object.array_object = array
	return array
}

pub fn ArrayObject.create_from(mut vm VM, realm &Realm, elements []Value, prototype &Object) !&ArrayObject {
	if use_fresh_array_storage() && u64(elements.len) < u64(0xffffffff) {
		array := ArrayObject.create(mut vm, realm, u64(elements.len), prototype)!
		mut object := array.object
		if object.has_dense_array_properties() {
			mut values := []Value{cap: elements.len}
			values << elements
			object.set_shaped_values(values)
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.packed_array_elements_initialized += u64(elements.len) }
			}
		} else {
			mut properties := []OwnProperty{len: elements.len}
			for index, value in elements {
				properties[index] = own_property_record(PropertyName.from_number(u32(index)), value,
					dense_array_attributes)
			}
			object.set_dictionary_properties(properties)
		}
		record_fresh_array_storage()
		return array
	}
	array := ArrayObject.create(mut vm, realm, 0, prototype)!
	mut object := array.object
	for index, element in elements {
		defined := object.create_data_property_or_throw(mut vm, PropertyName.from_number(u32(index)),
			element)!
		assert defined
	}
	return array
}

@[inline]
fn (object &Object) has_dense_array_properties() bool {
	return object.property_shape != unsafe { nil } && object.property_shape.dense_array
}

@[inline]
fn (object &Object) dense_array_property_position(key PropertyName) int {
	return if is_array_index_key(key) && u64(key.number) < u64(object.properties.len) { int(key.number) } else { -1 }
}

@[inline]
fn is_dense_array_property(property OwnProperty, index int) bool {
	return is_array_index_key(property.key) && u64(property.key.number) == u64(index)
		&& property.metadata().attributes == dense_array_attributes
}

fn (mut object Object) truncate_dense_array_properties(length int) {
	mut values := object.shaped_values()
	// Unused capacity must keep no references after a shrink.
	for index in length .. values.len { values[index] = Value{} }
	object.properties.len = length
}

pub fn (array &ArrayObject) length_descriptor() PropertyDescriptor {
	return PropertyDescriptor{
		value:        Value.from_f64(f64(array.length))
		writable:     array.length_writable
		enumerable:   false
		configurable: false
	}
}

// Array.cpp::set_length follows the optimized ephemeral-property body.
// Values that require coercion go through both conversions before descriptor
// validation, since either can change the array's length or writability.
pub fn (mut array ArrayObject) set_length(mut vm VM, descriptor PropertyDescriptor) !bool {
	mut new_length := array.length
	if value := descriptor.value {
		mut number_length := f64(0)
		if value.is_number() {
			number_length = value.as_double()
			// Guard the cast, including NaN, before checking for a fraction.
			if !(number_length >= 0 && number_length <= f64(0xffffffff)) {
				return vm.throw_error_type(.range_error, .invalid_length, 'array')
			}
			new_length = u32(number_length)
		} else {
			new_length = value.to_u32(mut vm)!
			number_length = value.to_number(mut vm)!.as_double()
		}
		if f64(new_length) != number_length {
			return vm.throw_error_type(.range_error, .invalid_length, 'array')
		}
	}
	new_writable := descriptor.writable or { true }
	if descriptor.configurable or { false } { return false }
	if descriptor.enumerable or { false } { return false }
	if !descriptor.is_generic_descriptor() && descriptor.is_accessor_descriptor() { return false }
	if !array.length_writable {
		if descriptor.writable or { false } { return false }
		if new_length != array.length { return false }
	}
	success := array.set_array_like_size(new_length)
	if !new_writable { array.length_writable = false }
	return success
}

// IndexedProperties.cpp::GenericIndexedPropertyStorage::set_array_like_size:
// retain the highest non-configurable index, delete only the configurable
// entries above that boundary, and publish the resulting length on failure.
@[direct_array_access]
fn (mut array ArrayObject) set_array_like_size(new_length u32) bool {
	if new_length >= array.length {
		array.length = new_length
		return true
	}
	mut object := array.object
	if object.has_dense_array_properties() {
		if u64(new_length) < u64(object.properties.len) {
			object.truncate_dense_array_properties(int(new_length))
		}
		array.length = new_length
		return true
	}
	mut properties := object.dictionary_properties()
	mut highest_non_configurable := ?u32(none)
	mut removable := false
	for index in 0 .. object.properties.len {
		property := unsafe { &properties[index] }
		if property.key.is_number() && property.key.number >= new_length {
			if !property.configurable {
				if highest := highest_non_configurable {
					if property.key.number > highest { highest_non_configurable = property.key.number }
				} else {
					highest_non_configurable = property.key.number
				}
			} else {
				removable = true
			}
		}
	}
	boundary := if highest := highest_non_configurable { highest + 1 } else { new_length }
	// Compact in place, keeping order. Rebuilding the list on every shrink
	// made each pop() allocate and copy the whole array (and the arena kept
	// every copy).
	if removable {
		mut write := 0
		for read in 0 .. object.properties.len {
			property := properties[read]
			if property.key.is_number() && property.key.number >= boundary && property.configurable {
				continue
			}
			if write != read { properties[write] = property }
			write++
		}
		// A conservative collector also scans the unused capacity.
		for index in write .. object.properties.len { properties[index] = OwnProperty{} }
		unsafe {
			properties.len = write
		}
		object.set_dictionary_properties(properties)
	}
	array.length = boundary
	return highest_non_configurable == none
}

pub fn (mut array ArrayObject) internal_define_own_property(mut vm VM, key PropertyName, descriptor PropertyDescriptor) !bool {
	if key.is_length_property() { return array.set_length(mut vm, descriptor) }
	if key.is_number() && key.number >= array.length && !array.length_writable { return false }
	mut object := array.object
	// Object.cpp::indexed_put, reached through ordinary descriptor storage,
	// updates the length only after a successful numeric-property definition.
	return object.ordinary_define_own_property(key, descriptor)
}

// Runtime/Value.cpp::IsArray. Revoked proxies throw even for non-array targets.
pub fn (value Value) is_array(mut vm VM) !bool {
	if !value.is_object() { return false }
	mut object := value.as_object()
	for {
		vm.consume_execution_budget()!
		if object.array_object != none { return true }
		proxy := object.exotic_slots.proxy_object or { return false }
		object = proxy.operands(mut vm)!.target
	}
	return false
}
