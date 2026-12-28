module libjs

fn test_source_unchecked_ascii_owns_all_bytes_with_native_char_units() {
	mut input := []u8{len: 256, init: u8(index)}
	text := utf16_string_from_ascii_without_validation(input)
	assert text.has_ascii_storage()
	assert !text.has_short_ascii_storage()
	assert text.str().bytes() == input
	for index, unit in text.code_units() {
		assert unit == u16(char(u8(index)))
	}
	assert text.code_units()[0] == 0
	// The Source native macOS probe proves this signed plain-char projection.
	$if macos {
		assert text.code_units()[128] == 0xff80
		assert text.code_units()[255] == 0xffff
	}
	input[0] = u8(`Z`)
	assert text.code_units()[0] == 0
	assert text.str().bytes()[0] == 0
	mut returned := text.code_units()
	returned[255] = 0
	assert text.code_units()[255] == u16(char(u8(255)))
	copy := text.clone()
	assert copy.has_ascii_storage()
	assert copy.str().bytes()[255] == 255
	assert copy.code_units() == text.code_units()
}

fn test_source_unchecked_ascii_retains_short_and_long_storage_and_raw_wtf8_bytes() {
	limit := int(sizeof(voidptr)) - int(sizeof(u8))
	for length in [0, 1, limit, limit + 1] {
		input := []u8{len: length, init: 0xff}
		text := utf16_string_from_ascii_without_validation(input)
		assert text.has_ascii_storage()
		assert text.has_short_ascii_storage() == (length <= limit)
		assert text.str().bytes() == input
		assert text.code_units().len == length
		assert text.to_well_formed().str() == text.str()
	}
	bytes := [u8(0xed), 0xa0, 0x80, 0, 0xff, 0xe2, 0x82]
	text := utf16_string_from_ascii_without_validation(bytes)
	assert text.str().bytes() == bytes
	assert text.code_units().len == bytes.len
	assert text.code_units() != utf16_string_from_utf8_without_validation(bytes.bytestr()).code_units()
}

fn test_source_unchecked_ascii_stale_internal_units_cannot_reuse_raw_bytes() {
	text := utf16_string_from_ascii_without_validation([u8(0xff), 0])
	mut units := text.as_slice()
	units[0] = 0xd800
	assert !text.has_ascii_storage()
	assert !text.has_short_ascii_storage()
	assert text.str().bytes() == [u8(0xed), 0xa0, 0x80, 0]
	copy := text.clone()
	assert !copy.has_ascii_storage()
	assert copy.str() == text.str()
	units[0] = u16(`A`)
	assert text.has_ascii_storage()
	assert text.str() == 'A\x00'
	assert text.clone().str() == text.str()
	// IPC ASCII construction retains its own validating boundary.
	if _ := utf16_string_from_code_units_with_storage([u16(255)], true) {
		assert false
	}
}

fn test_ascii_payload_clone_stays_independent_when_a_shallow_copy_changes_units() {
	original := utf16_string_from_ascii_without_validation([u8(255), 0])
	shallow := original
	cloned := original.clone()
	mut units := original.as_slice()
	units[0] = u16(`A`)
	assert shallow.str() == 'A\x00'
	assert cloned.str().bytes() == [u8(255), 0]
	assert cloned.code_units() == [u16(char(u8(255))), 0]
	assert utf16_string_from_ascii_without_validation([]u8{}).str() == ''
	assert sizeof(Utf16String) <= 2 * sizeof(voidptr) + sizeof(int)
}

fn test_copy_short_ascii_checks_current_units_and_destination_capacity() {
	mut buffer := [64]u8{}
	assert utf16_string('a'.repeat(63)).copy_short_ascii(mut buffer) == 63
	assert buffer[62] == 97 && buffer[63] == 0
	assert utf16_string('b'.repeat(64)).copy_short_ascii(mut buffer) == -1
	assert buffer[0] == 97
	assert utf16_string('').copy_short_ascii(mut buffer) == 0
	assert buffer[0] == 0
	assert utf16_string('a\x00b\x7f').copy_short_ascii(mut buffer) == 4
	assert buffer[..5] == [u8(97), 0, 98, 127, 0]
	assert utf16_string('xé').copy_short_ascii(mut buffer) == -1
	assert utf16_string_from_code_units([u16(0xd800)]).copy_short_ascii(mut buffer) == -1
	assert utf16_string_from_ascii_without_validation([u8(0xff)]).copy_short_ascii(mut buffer) == -1
}

fn test_extended_ascii_lookup_copy_bounds() {
	mut buffer := [128]u8{}
	assert utf16_string('x'.repeat(127)).copy_short_ascii(mut buffer) == 127
	assert buffer[126] == `x` && buffer[127] == 0
	assert utf16_string('a'.repeat(128)).copy_short_ascii(mut buffer) == -1
	assert buffer[0] == `x`
	assert utf16_string('a'.repeat(90) + 'é').copy_short_ascii(mut buffer) == -1
}
