// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

// Runtime/ArgumentsObject.cpp and AbstractOperations.cpp. Parameter bindings
// have stable indices in this port's declarative environment. Keep the actual
// environment alive when an arguments object escapes its call frame.
const arguments_binding_name = utf16_string('arguments')
const arguments_callee_key = PropertyName.from_str('callee')
// VOX_LIBJS_MAP_EMPTY_ARGUMENTS=1 restores the previous construction: no
// reserved property storage, and a parameter map that keeps the call
// environment alive even when no argument aliases a parameter.
const map_empty_arguments = os.getenv('VOX_LIBJS_MAP_EMPTY_ARGUMENTS') == '1'

@[heap]
struct ArgumentsObject {
mut:
	environment &FunctionEnvironment
	// ParameterMap: the binding index for each mapped argument index, or -1
	// once the mapping is removed. Arguments past the list are never mapped.
	parameter_bindings []int
}

fn (arguments &ArgumentsObject) mapped_binding(key PropertyName) ?int {
	if key.is_number() && key.number < u32(arguments.parameter_bindings.len) {
		index := arguments.parameter_bindings[key.number]
		if index >= 0 { return index }
	}
	return none
}

fn (mut arguments ArgumentsObject) unmap(key PropertyName) {
	if key.is_number() && key.number < u32(arguments.parameter_bindings.len) {
		arguments.parameter_bindings[key.number] = -1
	}
}

fn (arguments &ArgumentsObject) mapped_value(key PropertyName) ?Value {
	index := arguments.mapped_binding(key) or { return none }
	return arguments.environment.bindings[index].value
}

fn (mut arguments ArgumentsObject) define_own_property(mut object Object, key PropertyName, descriptor PropertyDescriptor) bool {
	binding := arguments.mapped_binding(key)
	mut adjusted := descriptor
	if binding != none && descriptor.is_data_descriptor() && descriptor.value == none
		&& descriptor.writable == ?bool(false) {
		adjusted.value = arguments.mapped_value(key)
	}
	if !object.ordinary_define_own_property(key, adjusted) { return false }
	if index := binding {
		if descriptor.is_accessor_descriptor() {
			arguments.unmap(key)
		} else {
			if value := descriptor.value { arguments.environment.bindings[index].value = value }
			if descriptor.writable == ?bool(false) { arguments.unmap(key) }
		}
	}
	return true
}

$if test {
	__global map_empty_arguments_for_test bool
}

@[inline]
fn maps_empty_arguments() bool {
	$if test { if map_empty_arguments_for_test { return true } }
	return map_empty_arguments
}

fn create_arguments_object(mut vm VM, function &ECMAScriptFunction, environment &FunctionEnvironment, values []Value) !&Object {
	$if test { if argument_allocation_diagnostic_for_test { argument_objects_created_for_test++ } }
	realm := function.realm_
	mut object := Object.create(realm, realm.object_prototype)
	object.class_name = 'Arguments'
	object.is_arguments_object = true
	if !maps_empty_arguments() { object.reserve_properties(u32(values.len) + 3) }
	object.define_direct_property(vm.length_key(), Value.from_i32(values.len),
		attribute_writable | attribute_configurable)
	for index, value in values {
		object.define_direct_property(PropertyName.from_number(u32(index)), value,
			attribute_writable | attribute_enumerable | attribute_configurable)
	}
	// Use the intrinsic, even if user code replaces Array.prototype.values.
	object.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_iterator()),
		realm.array_prototype_values, attribute_writable | attribute_configurable)
	if function.data.is_strict_mode || !function.data.simple_parameters() {
		thrower := realm.throw_type_error_function or { panic('Missing ThrowTypeError intrinsic') }
		object.define_direct_property(arguments_callee_key,
			Value.from_accessor(Accessor.create(thrower, thrower, none)), 0)
	} else {
		parameters := function.data.parameter_list()
		mapped := if values.len < parameters.len { values.len } else { parameters.len }
		if mapped == 0 && !maps_empty_arguments() {
			// No argument aliases a parameter, so the parameter map stays empty
			// and the object behaves as an ordinary one. It need not keep the
			// frame's environment alive.
			object.define_direct_property(arguments_callee_key, Value.from_object(function.object),
				attribute_writable | attribute_configurable)
			return object
		}
		// Mapped arguments can outlive the frame and refer to its binding slots.
		expose_function_environment(environment)
		mut argument_values := &ArgumentsObject{
			environment:        environment
			parameter_bindings: []int{len: mapped, init: -1}
		}
		// A repeated sloppy-mode name maps only its last occurrence.
		for index in 0 .. mapped {
			name := *(parameters[index].binding as IdentifierBinding).identifier.name
			mut repeated := false
			for later in index + 1 .. parameters.len {
				if *(parameters[later].binding as IdentifierBinding).identifier.name == name {
					repeated = true
					break
				}
			}
			if !repeated { argument_values.parameter_bindings[index] = environment.find_binding_index(name) }
		}
		object.mut_exotic_slots().arguments_object = argument_values
		object.define_direct_property(arguments_callee_key, Value.from_object(function.object),
			attribute_writable | attribute_configurable)
	}
	return object
}

fn (function &ECMAScriptFunction) needs_arguments_binding() bool {
	return function.compute_arguments_binding(true)
}

fn (function &ECMAScriptFunction) compute_arguments_binding(record_elision bool) bool {
	if function.data.released { return function.data.released_needs_arguments }
	if function.data.is_arrow_function { return false }
	scope := function.data.body.kind.scope() or { return false }
	if data := scope.function_scope_data {
		if data.has_argument_parameter { return false }
		if function.data.simple_parameters() && (data.has_function_named_arguments
			|| data.has_lexically_declared_arguments) { return false }
	}
	if !function.arguments_are_unobservable(scope) { return true }
	$if test {
		if record_elision && argument_allocation_diagnostic_for_test { argument_objects_elided_for_test++ }
	}
	return false
}
