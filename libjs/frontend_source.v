module libjs

import os

const source_text_byte_scan = os.getenv('VOX_LIBJS_SOURCE_TEXT_BYTE_SCAN') == '1'

fn source_text_is_ascii(source string) bool {
	mut index := 0
	if !source_text_byte_scan {
		for index <= source.len - 8 {
			mut word := u64(0)
			// A received or mapped source may start on an unaligned byte.
			unsafe { C.memcpy(&word, source.str + index, sizeof(word)) }
			if word & u64(0x8080808080808080) != 0 { return false }
			index += 8
		}
	}
	for index < source.len {
		if unsafe { source.str[index] } >= 0x80 { return false }
		index++
	}
	return true
}

// ASCII script assets can widen directly into the lexer buffer. Keep the
// existing UTF-8 decoder for sources containing non-ASCII bytes.
@[direct_array_access]
fn source_utf16(source string) []u16 {
	if !source_text_is_ascii(source) { return utf16(source) }
	mut units := []u16{len: source.len}
	for index, byte in source {
		units[index] = u16(byte)
	}
	return units
}
