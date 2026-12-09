// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

fn legacy_property_name(key PropertyName) Utf16String {
	return if key.is_number() { utf16_string(key.number.str()) } else { key.as_string() }
}

// WebIDL named-property visibility uses ordinary own storage on the receiver,
// then checked prototype operations so author Proxy traps can throw or mutate.
fn (object &Object) legacy_named_property_exposed(mut vm VM, key PropertyName) !bool {
	if key.is_symbol() { return false }
	legacy := object.exotic_object_slots().legacy_platform_object or { return false }
	native := legacy.named_properties or { return false }
	// A name that an ordinary prototype defines, such as a collection's
	// `length`, is never exposed. Find it before asking the native object,
	// which may scan all its elements. Exotic holders keep the full order.
	if !legacy.legacy_override_builtins && legacy_prototype_defines(object, key) { return false }
	if !native.is_supported_property_name(legacy_property_name(key)) { return false }
	if object.find_own_property(key) >= 0 { return false }
	if legacy.legacy_override_builtins { return true }
	mut prototype := object.get_prototype_of_checked(mut vm)!.prototype
	for {
		holder := prototype or { break }
		vm.consume_execution_budget()!
		is_named_properties_object := if metadata := holder.exotic_object_slots().legacy_platform_object { metadata.is_named_properties_object } else { false }
		if !is_named_properties_object && holder.has_own_property_checked(mut vm, key)! { return false }
		prototype = holder.get_prototype_of_checked(mut vm)!.prototype
	}
	return true
}

const legacy_named_prototype_precheck = os.getenv('VOX_LIBJS_LEGACY_NAMED_FULL_ORDER') == ''

// Whether a prototype before any exotic holder has `key` as an ordinary own
// property. Such holders have no observable [[GetOwnProperty]] or
// [[GetPrototypeOf]], so the answer does not depend on when they are asked.
fn legacy_prototype_defines(object &Object, key PropertyName) bool {
	if !legacy_named_prototype_precheck { return false }
	mut prototype := object.prototype
	for {
		holder := prototype or { return false }
		if voidptr(holder.exotic_slots) != voidptr(empty_exotic_object_slots) || holder.array_object != none {
			return false
		}
		if holder.find_own_property(key) >= 0 { return true }
		prototype = holder.prototype
	}
	return false
}

fn (object &Object) legacy_get_own_property_checked(mut vm VM, key PropertyName) !OwnPropertyResult {
	legacy := object.exotic_object_slots().legacy_platform_object or { return OwnPropertyResult{descriptor: object.internal_get_own_property(key)} }
	// A missing array index cannot fall through to a named property.
	if !(key.is_number() && legacy.indexed_properties != none) {
		if native := legacy.named_properties {
			if object.legacy_named_property_exposed(mut vm, key)! {
				return OwnPropertyResult{descriptor: PropertyDescriptor{
					value: native.named_property_value(legacy_property_name(key))
					writable: legacy.named_setter != none
					enumerable: !legacy.legacy_unenumerable_named_properties
					configurable: true
				}}
			}
		}
	}
	return OwnPropertyResult{descriptor: object.internal_get_own_property(key)}
}

struct LegacyNamedDefinition {
	handled bool
	success bool
}

// Native named setters own new as well as existing string names. Existing
// ordinary own properties retain ordinary definition unless override is enabled.
fn (object &Object) legacy_define_named_property(mut vm VM, key PropertyName, descriptor PropertyDescriptor) !LegacyNamedDefinition {
	if key.is_symbol() { return LegacyNamedDefinition{} }
	legacy := object.exotic_object_slots().legacy_platform_object or { return LegacyNamedDefinition{} }
	native := legacy.named_properties or { return LegacyNamedDefinition{} }
	if !legacy.legacy_override_builtins && object.find_own_property(key) >= 0 { return LegacyNamedDefinition{} }
	if setter := legacy.named_setter {
		if !descriptor.is_data_descriptor() { return LegacyNamedDefinition{handled:true} }
		setter.set_named_property(mut vm, legacy_property_name(key), descriptor.value or { js_undefined() })!
		return LegacyNamedDefinition{handled:true,success:true}
	}
	return LegacyNamedDefinition{handled:native.is_supported_property_name(legacy_property_name(key))}
}

fn (object &Object) legacy_named_property_keys(mut vm VM) ![]PropertyName {
	legacy := object.exotic_object_slots().legacy_platform_object or { return object.own_property_keys() }
	native := legacy.named_properties or { return object.own_property_keys() }
	mut keys := if host := object.exotic_object_slots().host_properties { host.own_property_keys() } else { []PropertyName{} }
	mut seen := map[string]bool{}
	for key in keys { vm.consume_execution_budget()!; seen[property_name_identity(key)] = true }
	for name in native.supported_property_names() {
		vm.consume_execution_budget()!
		key := PropertyName.from_utf16(name)
		if seen[property_name_identity(key)] { continue }
		if object.legacy_named_property_exposed(mut vm, key)! {
			keys << key; seen[property_name_identity(key)] = true
		}
	}
	// Legacy keys use native indices, visible names, ordinary strings, symbols.
	for symbols in [false, true] {
		for index in 0 .. object.properties.len {
			vm.consume_execution_budget()!
			key := object.own_key_at(index)
			if key.is_symbol() != symbols { continue }
			if key.is_symbol() && key.as_symbol().is_private() { continue }
			identity := property_name_identity(key)
			if !seen[identity] { keys << key; seen[identity] = true }
		}
	}
	return keys
}
