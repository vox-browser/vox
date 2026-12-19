// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const direct_property_membership = os.getenv('VOX_LIBJS_DIRECT_PROPERTY_MEMBERSHIP') != '0'

// The original nonthrowing Object helpers inspect concrete engine records.
// Script-visible internal methods use these checked entry points so exotic
// operations can complete abruptly. Wrappers keep absence distinct from throw.
pub struct OwnPropertyResult {
pub:
	descriptor ?PropertyDescriptor
}

pub struct PrototypeResult {
pub:
	prototype ?&Object
}

pub fn (object &Object) get_own_property_checked(mut vm VM, key PropertyName) !OwnPropertyResult {
	if proxy := object.exotic_slots.proxy_object { return proxy.get_own_property(mut vm, key) }
	if metadata := object.exotic_object_slots().legacy_platform_object {
		if metadata.named_properties != none {
			return object.legacy_get_own_property_checked(mut vm, key)
		}
	}
	return OwnPropertyResult{ descriptor: object.internal_get_own_property(key) }
}

pub fn (object &Object) own_property_keys_checked(mut vm VM) ![]PropertyName {
	if proxy := object.exotic_slots.proxy_object { return proxy.own_keys(mut vm) }
	if metadata := object.exotic_object_slots().legacy_platform_object {
		if metadata.named_properties != none { return object.legacy_named_property_keys(mut vm) }
	}
	if array := object.exotic_object_slots().typed_array {
		record := make_typed_array_with_buffer_witness_record(array, .seq_cst)
		if !is_typed_array_out_of_bounds(record) {
			// Charge the dense key list before allocating it. Native own-key
			// enumeration has no author callbacks between this witness and copy.
			for _ in 0 .. typed_array_length(record) { vm.consume_execution_budget()! }
		}
	}
	return object.own_property_keys()
}

pub fn (object &Object) has_own_property_checked(mut vm VM, key PropertyName) !bool {
	return object.get_own_property_checked(mut vm, key)!.descriptor != none
}

pub fn (object &Object) has_property_checked(mut vm VM, key PropertyName) !bool {
	mut current := ?&Object(object)
	for {
		holder := current or { return false }
		vm.consume_execution_budget()!
		if direct_property_membership
			&& voidptr(holder.exotic_slots) == voidptr(empty_exotic_object_slots) {
			// Membership needs only the live key. Ordinary accessors count
			// without materializing their descriptors or calling a getter.
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.direct_property_membership_checks++ }
			}
			if (holder.array_object != none && key.is_length_property())
				|| holder.find_own_property(key) >= 0 {
				return true
			}
		} else {
			if proxy := holder.exotic_slots.proxy_object {
				if vm.did_reach_stack_space_limit() {
					return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
				}
				return proxy.has(mut vm, key)
			}
			if array := holder.exotic_object_slots().typed_array {
				if index := typed_array_property_index(key) {
					return is_valid_integer_index(array, index)
				}
			}
			if holder.get_own_property_checked(mut vm, key)!.descriptor != none { return true }
		}
		current = holder.prototype
	}
	return false
}

pub fn (object &Object) get_prototype_of_checked(mut vm VM) !PrototypeResult {
	if proxy := object.exotic_slots.proxy_object { return proxy.get_prototype_of(mut vm) }
	return PrototypeResult{ prototype: object.internal_get_prototype_of() }
}

pub fn (mut object Object) set_prototype_of_checked(mut vm VM, prototype ?&Object) !bool {
	if proxy := object.exotic_slots.proxy_object {
		return proxy.set_prototype_of(mut vm, prototype)
	}
	changed := object.internal_set_prototype_of(prototype)
	if changed { vm.note_intrinsic_mutation(voidptr(object)) }
	return changed
}

pub fn (object &Object) is_extensible_checked(mut vm VM) !bool {
	if proxy := object.exotic_slots.proxy_object { return proxy.is_extensible(mut vm) }
	return object.internal_is_extensible()
}

pub fn (mut object Object) prevent_extensions_checked(mut vm VM) !bool {
	if proxy := object.exotic_slots.proxy_object { return proxy.prevent_extensions(mut vm) }
	return object.internal_prevent_extensions()
}

pub fn (mut object Object) delete_checked(mut vm VM, key PropertyName) !bool {
	vm.note_intrinsic_mutation(voidptr(object))
	if proxy := object.exotic_slots.proxy_object { return proxy.delete_property(mut vm, key) }
	if metadata := object.exotic_object_slots().legacy_platform_object {
		if !(key.is_number() && metadata.indexed_properties != none) && metadata.named_properties != none {
			if object.legacy_named_property_exposed(mut vm, key)! {
				if deleter := metadata.named_deleter {
					return deleter.delete_named_property(mut vm, legacy_property_name(key))
				}
				return false
			}
		}
	}
	return object.internal_delete(key)
}

pub fn (object &Object) test_integrity_level_checked(mut vm VM, level IntegrityLevel) !bool {
	if object.is_extensible_checked(mut vm)! { return false }
	for key in object.own_property_keys_checked(mut vm)! {
		if descriptor := object.get_own_property_checked(mut vm, key)!.descriptor {
			if descriptor.configurable or { false } { return false }
			if level == .frozen && descriptor.is_data_descriptor() && (descriptor.writable or { false }) {
				return false
			}
		}
	}
	return true
}
