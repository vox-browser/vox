module libjs

$if gcboehm ? {
	fn C.GC_gcollect()
}

@[noinline]
fn utf16_span_from_subrange() Utf16String {
	units := []u16{len: 512, init: u16(index)}
	return Utf16String.from_units(units[255..258])
}

fn test_utf16_string_owns_compact_span_and_copies_public_units() {
	assert sizeof(Utf16String) <= 2 * sizeof(voidptr) + sizeof(int)
	assert Utf16String{}.code_units() == []u16{}
	text := utf16_span_from_subrange()
	$if gcboehm ? { C.GC_gcollect() }
	view := text.as_slice()
	assert view.len == 3 && view.cap == 3
	assert view == [u16(255), 256, 257]
	mut copy := text.code_units()
	copy[0] = 0xd800
	copy << u16(42)
	assert text.as_slice() == [u16(255), 256, 257]
}

fn test_utf16_key_comparison_uses_exact_code_units() {
	units := [u16(0), 0xd800, 0x1234, 0xdc00, 0]
	left := Utf16String.from_units(unsafe { units[1..4] })
	same := Utf16String.from_slice([u16(0xd800), 0x1234, 0xdc00])
	different := Utf16String.from_slice([u16(0xd800), 0x1235, 0xdc00])
	assert left == same
	assert left != different
	assert PropertyName.from_utf16(left) == PropertyName.from_utf16(same)
	assert PropertyName.from_utf16(left) != PropertyName.from_utf16(different)
	assert Utf16String.from_slice([u16(0xdc00)]) == Utf16String.from_slice([u16(0xdc00)])
	assert PropertyName{} == PropertyName.from_utf16(Utf16String{})
}
