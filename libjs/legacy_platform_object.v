// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

// VOX_LIBJS_GENERIC_LEGACY_INDEXED_READS=1 reads supported indices through
// [[GetOwnProperty]].
const generic_legacy_indexed_reads = os.getenv('VOX_LIBJS_GENERIC_LEGACY_INDEXED_READS') == '1'

$if test {
	__global generic_legacy_indexed_reads_for_test bool
	pub fn set_generic_legacy_indexed_reads_for_testing(enabled bool) {
		generic_legacy_indexed_reads_for_test = enabled
	}
}

@[inline]
fn reads_legacy_indices_generically() bool {
	$if test { if generic_legacy_indexed_reads_for_test { return true } }
	return generic_legacy_indexed_reads
}

// WebIDL legacy platform objects retain their native indexed owner. These
// hooks are separate from HostProperties: module namespaces and other native
// property providers must keep their own object semantics.
pub interface LegacyIndexedProperties {
	is_supported_property_index(u32) bool
}

// [[Get]] of a supported index returns its value without building the
// descriptor [[GetOwnProperty]] would; none falls back to the full path.
pub interface LegacyIndexedValues {
	indexed_property_value(u32) ?Value
}

pub interface LegacyIndexedPropertySetter {
	set_indexed_property(mut VM, u32, Value) !
}

// The initial named families have readonly getters. Keep UTF-16 names intact
// at the engine boundary; native owners supply their own supported names.
pub interface LegacyNamedProperties {
	is_supported_property_name(Utf16String) bool
	named_property_value(Utf16String) Value
	supported_property_names() []Utf16String
}

pub interface LegacyNamedPropertySetter {
	set_named_property(mut VM, Utf16String, Value) !
}

pub interface LegacyNamedPropertyDeleter {
	delete_named_property(mut VM, Utf16String) !bool
}

pub struct LegacyPlatformObject {
pub:
	indexed_properties ?LegacyIndexedProperties
	indexed_values ?LegacyIndexedValues
	indexed_setter ?LegacyIndexedPropertySetter
	named_properties ?LegacyNamedProperties
	named_setter ?LegacyNamedPropertySetter
	named_deleter ?LegacyNamedPropertyDeleter
	legacy_override_builtins bool
	legacy_unenumerable_named_properties bool
	is_named_properties_object bool
}

fn (object &Object) legacy_indexed_descriptor(key PropertyName, descriptor PropertyDescriptor) PropertyDescriptor {
	if key.is_number() {
		if legacy := object.exotic_object_slots().legacy_platform_object {
			if legacy.indexed_properties != none {
				return PropertyDescriptor{value: descriptor.value, writable: legacy.indexed_setter != none, enumerable: true, configurable: true}
			}
		}
	}
	return descriptor
}

fn (object &Object) legacy_define_indexed_property(mut vm VM, key PropertyName, descriptor PropertyDescriptor) !bool {
	if !descriptor.is_data_descriptor() { return false }
	legacy := object.exotic_object_slots().legacy_platform_object or { return false }
	setter := legacy.indexed_setter or { return false }
	setter.set_indexed_property(mut vm, key.number, descriptor.value or { js_undefined() })!
	return true
}
