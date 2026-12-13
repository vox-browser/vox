module libjs

import os

// A primitive string's own properties are `length` and its in-range integer
// indices (StringGetOwnProperty), so any key that can be neither reads
// String.prototype, through the site's hinted slot. Returns the special empty
// value when the caller must use the ordinary lookup.
@[inline]
fn (mut vm VM) string_prototype_method_read(name &PrimitiveString, hint &u32) Value {
	if !shaped_string_prototype_reads || !use_direct_property_reads() || !use_wide_property_hints()
		|| name.utf16.count == 0 || matches_builtin_length(&name.utf16) {
		return js_special_empty_value()
	}
	first := name.utf16.as_slice()[0]
	if first >= `0` && first <= `9` { return js_special_empty_value() }
	prototype := vm.realm().string_prototype or { return js_special_empty_value() }
	value := string_prototype_hinted_value(prototype, name, hint)
	if !value.is_special_empty_value() {
		$if test { shaped_string_prototype_reads_for_test++ }
		record_direct_property_read()
	}
	return value
}

// A method read on a primitive string (s.charCodeAt): String.prototype's own
// data property, by the read site's hinted slot or else by lookup, which
// records the slot. String.prototype is a String exotic object over "", whose
// exotic own properties are only `length`, so the shaped object reads refuse
// it; the caller has excluded `length` and index keys. Returns the special
// empty value when the property is an accessor or not an own property.
fn string_prototype_hinted_value(prototype &Object, name &PrimitiveString, hint &u32) Value {
	if prototype.exotic_slots.proxy_object != none
		|| prototype.exotic_object_slots().host_properties != none {
		return js_special_empty_value()
	}
	position := unsafe { *hint }
	if position < u32(prototype.properties.len)
		&& shaped_string_key_matches(prototype.own_key_at(int(position)), name) {
		value := prototype.own_property_value(int(position))
		if value.is_accessor() { return js_special_empty_value() }
		$if test { if property_hint_diagnostics { property_hint_hits++ } }
		return value
	}
	index := prototype.find_own_property(PropertyName.from_primitive_string(name))
	if index < 0 { return js_special_empty_value() }
	value := prototype.own_property_value(index)
	if value.is_accessor() { return js_special_empty_value() }
	unsafe {
		*hint = u32(index)
	}
	return value
}

// The running realm's String.prototype when compiled packed reads may read it
// for primitive strings: an ordinary prototype apart from its string record.
fn (vm &VM) packed_string_prototype() voidptr {
	if !shaped_string_prototype_reads || !native_packed_string_reads { return unsafe { nil } }
	prototype := vm.realm().string_prototype or { return unsafe { nil } }
	slots := prototype.exotic_object_slots()
	if slots.proxy_object != none || slots.host_properties != none || slots.legacy_platform_object != none
		|| prototype.array_object != none {
		return unsafe { nil }
	}
	return voidptr(prototype)
}

// Compiled packed reads of String.prototype methods on primitive strings;
// =0 leaves them to the read callback.
const native_packed_string_reads = os.getenv('VOX_LIBJS_NATIVE_PACKED_STRING_READS') != '0'
