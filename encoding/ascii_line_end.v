module encoding

// ascii_line_end returns the first CR or LF at or after start, or source.len.
// Source may be a bounded view and does not need a trailing zero byte.
pub fn ascii_line_end(source string, start int) int {
	if start < 0 || start > source.len { panic('line start is outside the input') }
	mut end := start
	// The zero-byte test identifies a word to inspect byte by byte. This keeps
	// the first terminator independent of byte order and allows unaligned input.
	for end <= source.len - 8 {
		mut word := u64(0)
		unsafe { C.memcpy(&word, source.str + end, sizeof(word)) }
		cr := word ^ u64(0x0d0d0d0d0d0d0d0d)
		lf := word ^ u64(0x0a0a0a0a0a0a0a0a)
		if (((cr - u64(0x0101010101010101)) & ~cr) |
			((lf - u64(0x0101010101010101)) & ~lf)) & u64(0x8080808080808080) != 0 {
			break
		}
		end += 8
	}
	for end < source.len && unsafe { source.str[end] } !in [`\r`, `\n`] { end++ }
	return end
}
