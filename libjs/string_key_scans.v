module libjs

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

// Read the authoritative keys on every lookup. Length and identity reject
// most candidates without copying a property or dispatching a union comparison.
// No key, descriptor, absence or property-vector version is cached here.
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
	return find_string_key_in(shape.metadata, key)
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
