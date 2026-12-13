module libjs

import os

const filter_shaped_string_lookups = os.getenv('VOX_LIBJS_FILTER_SHAPED_STRING_LOOKUPS') != '0'
const index_shaped_string_lookups = os.getenv('VOX_LIBJS_INDEX_SHAPED_STRING_LOOKUPS') != '0'
const shaped_string_lookup_minimum = 4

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

// Reject definite misses with the filter and verify an indexed key when
// available. Ambiguous lookups scan the authoritative keys in order.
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
	if filter_shaped_string_lookups && shape.metadata.len >= shaped_string_lookup_minimum {
		bucket := shaped_string_key_bucket(key)
		if shape.string_key_filter & (u64(1) << bucket) == 0 {
			if shape_diagnostics {
				mut cache := shape.cache
				cache.filtered_string_lookups++
			}
			return -1
		}
		if index_shaped_string_lookups {
			lane := bucket & 15
			position := int((shape.string_key_positions >> (lane * 4)) & 15)
			if position < shape.metadata.len {
				candidate := unsafe { &(&PropertyMetadata(shape.metadata.data)[position]).key }
				matches := unsafe { candidate.equals(PropertyName{string_value: key}) }
				// A unique lane has only one possible match. With a
				// collision, a different key may still be in the shape.
				if matches || shape.string_key_collisions & (u16(1) << lane) == 0 {
					if shape_diagnostics {
						mut cache := shape.cache
						cache.indexed_string_lookups++
					}
					return if matches { position } else { -1 }
				}
			}
		}
	}
	return find_string_key_in(shape.metadata, key)
}

// The filter can reject a key only when its bit is clear.
@[inline]
fn shaped_string_key_bit(key &Utf16String) u64 {
	return u64(1) << shaped_string_key_bucket(key)
}

@[inline]
fn shaped_string_key_bucket(key &Utf16String) u64 {
	if key == unsafe { nil } || key.count == 0 { return 0 }
	prefix := u64(unsafe { key.units[0] })
	suffix := u64(unsafe { key.units[key.count - 1] })
	return (prefix ^ (suffix << 1) ^ (u64(key.count) * 13)) & 63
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
