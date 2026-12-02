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
