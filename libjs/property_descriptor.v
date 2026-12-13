module libjs

import os

// VOX_LIBJS_GENERIC_DESCRIPTOR_OBJECTS=1 builds descriptor objects through
// CreateDataPropertyOrThrow.
const generic_descriptor_objects = os.getenv('VOX_LIBJS_GENERIC_DESCRIPTOR_OBJECTS') == '1'

const descriptor_enumerable_key = PropertyName.from_str('enumerable')
const descriptor_configurable_key = PropertyName.from_str('configurable')
const descriptor_value_key = PropertyName.from_str('value')
const descriptor_writable_key = PropertyName.from_str('writable')
const descriptor_get_key = PropertyName.from_str('get')
const descriptor_set_key = PropertyName.from_str('set')
const descriptor_empty_key = PropertyName.from_str('')

// Runtime/PropertyDescriptor.{h,cpp}. Optional Value fields distinguish an
// omitted getter/setter from a present JavaScript undefined value. Present
// getter/setter fields must contain a callable object or undefined.
pub struct PropertyDescriptor {
pub mut:
	value        ?Value
	getter       ?Value
	setter       ?Value
	writable     ?bool
	enumerable   ?bool
	configurable ?bool
}

pub fn (descriptor PropertyDescriptor) is_accessor_descriptor() bool {
	return descriptor.getter != none || descriptor.setter != none
}

pub fn (descriptor PropertyDescriptor) is_data_descriptor() bool {
	return descriptor.value != none || descriptor.writable != none
}

pub fn (descriptor PropertyDescriptor) is_generic_descriptor() bool {
	return !descriptor.is_accessor_descriptor() && !descriptor.is_data_descriptor()
}

pub fn (descriptor PropertyDescriptor) is_empty() bool {
	return descriptor.is_generic_descriptor() && descriptor.enumerable == none
		&& descriptor.configurable == none
}

pub fn (mut descriptor PropertyDescriptor) complete() {
	if descriptor.is_generic_descriptor() || descriptor.is_data_descriptor() {
		if descriptor.value == none { descriptor.value = js_undefined() }
		if descriptor.writable == none { descriptor.writable = false }
	} else {
		if descriptor.getter == none { descriptor.getter = js_undefined() }
		if descriptor.setter == none { descriptor.setter = js_undefined() }
	}
	if descriptor.enumerable == none { descriptor.enumerable = false }
	if descriptor.configurable == none { descriptor.configurable = false }
}

pub fn (descriptor PropertyDescriptor) attributes() u8 {
	mut attributes := u8(0)
	if descriptor.writable or { false } { attributes |= attribute_writable }
	if descriptor.enumerable or { false } { attributes |= attribute_enumerable }
	if descriptor.configurable or { false } { attributes |= attribute_configurable }
	return attributes
}

// Runtime/PropertyDescriptor.cpp::FromPropertyDescriptor. The embedding supplies
// %Object.prototype% explicitly while the realm Intrinsics graph is pending.
$if test {
	__global generic_descriptor_objects_for_test bool
}

@[inline]
fn generic_descriptor_objects_for_testing() bool {
	$if test { return generic_descriptor_objects_for_test }
	return false
}

pub fn from_property_descriptor(mut vm VM, descriptor ?PropertyDescriptor, prototype ?&Object) Value {
	current := descriptor or { return js_undefined() }
	mut object := Object.create(vm.realm(), prototype)
	if !generic_descriptor_objects && !generic_descriptor_objects_for_testing() {
		// The object is new, ordinary and extensible, and its keys are
		// distinct, so each CreateDataPropertyOrThrow adds a default data
		// property. Append them directly, in the same order.
		object.reserve_properties(4)
		fields := attribute_writable | attribute_enumerable | attribute_configurable
		if value := current.value { object.append_own_property(own_property_record(descriptor_value_key, value, fields)) }
		if writable := current.writable {
			object.append_own_property(own_property_record(descriptor_writable_key, Value.from_bool(writable), fields))
		}
		if getter := current.getter { object.append_own_property(own_property_record(descriptor_get_key, getter, fields)) }
		if setter := current.setter { object.append_own_property(own_property_record(descriptor_set_key, setter, fields)) }
		if enumerable := current.enumerable {
			object.append_own_property(own_property_record(descriptor_enumerable_key, Value.from_bool(enumerable), fields))
		}
		if configurable := current.configurable {
			object.append_own_property(own_property_record(descriptor_configurable_key, Value.from_bool(configurable), fields))
		}
		return Value.from_object(object)
	}
	if value := current.value {
		_ = object.create_data_property_or_throw(mut vm, descriptor_value_key, value) or {
			panic(err)
		}
	}
	if writable := current.writable {
		_ = object.create_data_property_or_throw(mut vm, descriptor_writable_key,
			Value.from_bool(writable)) or { panic(err) }
	}
	if getter := current.getter {
		_ = object.create_data_property_or_throw(mut vm, descriptor_get_key, getter) or {
			panic(err)
		}
	}
	if setter := current.setter {
		_ = object.create_data_property_or_throw(mut vm, descriptor_set_key, setter) or {
			panic(err)
		}
	}
	if enumerable := current.enumerable {
		_ = object.create_data_property_or_throw(mut vm, descriptor_enumerable_key,
			Value.from_bool(enumerable)) or { panic(err) }
	}
	if configurable := current.configurable {
		_ = object.create_data_property_or_throw(mut vm, descriptor_configurable_key,
			Value.from_bool(configurable)) or { panic(err) }
	}
	return Value.from_object(object)
}

// Runtime/PropertyDescriptor.cpp::ToPropertyDescriptor. HasProperty/Get order is
// observable through inherited accessors and must precede mixed-kind validation.
pub fn to_property_descriptor(mut vm VM, argument Value) !PropertyDescriptor {
	if !argument.is_object() {
		return vm.throw_error_type(.type_error, .not_an_object, argument.str())
	}
	object := argument.as_object()
	mut descriptor := PropertyDescriptor{}
	if object.has_property_checked(mut vm, descriptor_enumerable_key)! {
		descriptor.enumerable =
			object.get(mut vm, descriptor_enumerable_key)!.to_boolean()
	}
	if object.has_property_checked(mut vm, descriptor_configurable_key)! {
		descriptor.configurable =
			object.get(mut vm, descriptor_configurable_key)!.to_boolean()
	}
	if object.has_property_checked(mut vm, descriptor_value_key)! {
		descriptor.value = object.get(mut vm, descriptor_value_key)!
	}
	if object.has_property_checked(mut vm, descriptor_writable_key)! {
		descriptor.writable = object.get(mut vm, descriptor_writable_key)!.to_boolean()
	}
	if object.has_property_checked(mut vm, descriptor_get_key)! {
		getter := object.get(mut vm, descriptor_get_key)!
		if !getter.is_function() && !getter.is_undefined() {
			return vm.throw_error_type(.type_error, .accessor_bad_field, 'get')
		}
		descriptor.getter = getter
	}
	if object.has_property_checked(mut vm, descriptor_set_key)! {
		setter := object.get(mut vm, descriptor_set_key)!
		if !setter.is_function() && !setter.is_undefined() {
			return vm.throw_error_type(.type_error, .accessor_bad_field, 'set')
		}
		descriptor.setter = setter
	}
	if descriptor.is_accessor_descriptor() && descriptor.is_data_descriptor() {
		return vm.throw_error_type(.type_error, .accessor_value_or_writable)
	}
	return descriptor
}

// AbstractOperations.cpp::IsCompatiblePropertyDescriptor.
pub fn is_compatible_property_descriptor(extensible bool, descriptor PropertyDescriptor, current ?PropertyDescriptor) bool {
	return validate_and_apply_property_descriptor(none, descriptor_empty_key, extensible,
		descriptor, current)
}

// AbstractOperations.cpp::ValidateAndApplyPropertyDescriptor. Property storage
// is the translated ordinary object's list rather than upstream Shape slots.
pub fn validate_and_apply_property_descriptor(object ?&Object, key PropertyName, extensible bool, descriptor PropertyDescriptor, current ?PropertyDescriptor) bool {
	assert !(descriptor.is_accessor_descriptor() && descriptor.is_data_descriptor())
	if current == none {
		if !extensible { return false }
		if target := object {
			mut receiver := unsafe { &Object(target) }
			value := if descriptor.is_accessor_descriptor() {
				Value.from_accessor(Accessor.create(accessor_function(descriptor.getter or {
					js_undefined()
				}), accessor_function(descriptor.setter or { js_undefined() }), none))
			} else {
				descriptor.value or { js_undefined() }
			}
			receiver.define_direct_property(key, value, descriptor.attributes())
		}
		return true
	}
	previous := current
	if descriptor.is_empty() { return true }
	if !(previous.configurable or { false }) {
		if descriptor.configurable or { false } { return false }
		if enumerable := descriptor.enumerable {
			if enumerable != (previous.enumerable or { false }) { return false }
		}
		if !descriptor.is_generic_descriptor()
			&& descriptor.is_accessor_descriptor() != previous.is_accessor_descriptor() {
			return false
		}
		if previous.is_accessor_descriptor() {
			if getter := descriptor.getter {
				if !same_value(getter, previous.getter or { js_undefined() }) { return false }
			}
			if setter := descriptor.setter {
				if !same_value(setter, previous.setter or { js_undefined() }) { return false }
			}
		} else if !(previous.writable or { false }) {
			if descriptor.writable or { false } { return false }
			if value := descriptor.value {
				if !same_value(value, previous.value or { js_undefined() }) { return false }
			}
		}
	}
	if target := object {
		mut receiver := unsafe { &Object(target) }
		mut applied := descriptor
		if previous.is_data_descriptor() && descriptor.is_accessor_descriptor() {
			applied.complete()
		} else if previous.is_accessor_descriptor() && descriptor.is_data_descriptor() {
			applied.complete()
		} else if descriptor.is_accessor_descriptor()
			|| (previous.is_accessor_descriptor() && !descriptor.is_data_descriptor()) {
			applied.getter = descriptor.getter or { previous.getter or { js_undefined() } }
			applied.setter = descriptor.setter or { previous.setter or { js_undefined() } }
		} else {
			applied.value = descriptor.value or { previous.value or { js_undefined() } }
			applied.writable = descriptor.writable or { previous.writable or { false } }
		}
		// Enumerable/configurable survive a descriptor-kind transition unless
		// explicitly supplied, even though complete() filled default fields.
		applied.enumerable = descriptor.enumerable or { previous.enumerable or { false } }
		applied.configurable = descriptor.configurable or { previous.configurable or { false } }
		value := if applied.is_accessor_descriptor() {
			Value.from_accessor(Accessor.create(accessor_function(applied.getter or {
				js_undefined()
			}), accessor_function(applied.setter or { js_undefined() }), none))
		} else {
			applied.value or { js_undefined() }
		}
		receiver.define_direct_property(key, value, applied.attributes())
	}
	return true
}
