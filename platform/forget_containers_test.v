module platform

fn test_forget_map_clears_the_backing_values_and_allows_reuse() {
	number := 42
	value := &number
	mut entries := map[voidptr]&int{}
	entries[voidptr(1)] = value
	entries[voidptr(2)] = value
	entries.delete(voidptr(2))
	storage := map_storage(mut entries)
	assert storage.key_values.value_bytes == sizeof(voidptr)
	values := unsafe { &&int(storage.key_values.values) }
	assert voidptr(unsafe { values[0] }) == voidptr(value)
	forget_map(mut entries)
	assert entries.len == 0
	assert unsafe { values[0] == nil && values[1] == nil }
	entries[voidptr(3)] = value
	assert voidptr(entries[voidptr(3)] or { panic('missing replacement entry') }) == voidptr(value)
}
