module libjs

import os

const filter_shaped_string_lookups = os.getenv('VOX_LIBJS_FILTER_SHAPED_STRING_LOOKUPS') != '0'

$if test {
	__global string_key_scans_disabled bool
	__global string_key_scans_diagnostics bool
	__global string_key_scans u64
	pub fn set_string_key_scans_for_testing(enabled bool) { string_key_scans_disabled = !enabled }
	pub fn diagnose_string_key_scans_for_testing(enabled bool) u64 {
		previous := string_key_scans
		string_key_scans = 0
		string_key_scans_diagnostics = enabled
		return previous
	}
}

@[inline]
fn use_string_key_scans() bool {
	$if test {
		if string_key_scans_disabled { return false }
	}
	return true
}

// Use a shape's filter for definite misses. The remaining lookups scan the
// authoritative keys without copying properties or dispatching comparisons
// on other key types.
fn (object &Object) find_own_string_property(key &Utf16String) int {
	$if test {
		if string_key_scans_diagnostics { string_key_scans++ }
	}
	shape := object.property_shape
	if shape == unsafe { nil } {
		return find_string_key_in(object.dictionary_properties(), key)
	}
	if shape.dense_array { return -1 }
	$if test { assert shape.metadata.len == object.properties.len }
	if filter_shaped_string_lookups && shape.metadata.len >= 4
		&& shape.string_key_filter & shaped_string_key_bit(key) == 0 {
		if shape_diagnostics {
			mut cache := shape.cache
			cache.filtered_string_lookups++
		}
		return -1
	}
	return find_string_key_in(shape.metadata, key)
}

// The filter can reject a key only when its bit is clear. Colliding names
// still use the ordered, full UTF-16 comparison.
@[inline]
fn shaped_string_key_bit(key &Utf16String) u64 {
	if key == unsafe { nil } || key.count == 0 { return 1 }
	prefix := u64(unsafe { key.units[0] })
	suffix := u64(unsafe { key.units[key.count - 1] })
	return u64(1) << ((prefix ^ (suffix << 1) ^ (u64(key.count) * 13)) & 63)
}

// Both storage layouts keep a key in each record. Select the layout once
// and borrow only that field as the scan advances.
@[direct_array_access]
fn find_string_key_in[T](entries []T, key &Utf16String) int {
	length := if key == unsafe { nil } { 0 } else { key.count }
	units := if key == unsafe { nil } { unsafe { &u16(nil) } } else { key.units }
	for index in 0 .. entries.len {
		name := &entries[index].key
		if name.kind != .string_key { continue }
		candidate := name.string_value
		if voidptr(candidate) == voidptr(key) { return index }
		if candidate == unsafe { nil } {
			if length == 0 { return index }
			continue
		}
		if candidate.count == length && utf16_spans_equal(candidate.units, units, length) { return index }
	}
	return -1
}
