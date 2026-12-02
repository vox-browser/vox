module html

fn numeric_reference_saturation_code_points(input string) []rune {
	mut tokenizer := HTMLTokenizer.new(input)
	mut code_points := []rune{}
	for {
		token := tokenizer.next_token() or { break }
		if token.type_ == .end_of_file {
			break
		}
		assert token.type_ == .character
		code_points << token.code_point
	}
	return code_points
}

// 0x1_0000_0041 and 4294967361 are 2^32 + 'A'. Without saturation the u32
// accumulator wraps back to U+0041 instead of exceeding U+10FFFF.
fn test_overflowing_numeric_character_references_decode_to_replacement_character() {
	assert numeric_reference_saturation_code_points('&#x100000041;') == [rune(0xfffd)]
	assert numeric_reference_saturation_code_points('&#X100000041;') == [rune(0xfffd)]
	assert numeric_reference_saturation_code_points('&#4294967361;') == [rune(0xfffd)]
	// A much longer run must stay saturated rather than wrapping repeatedly.
	assert numeric_reference_saturation_code_points('&#x00000000000000000000000041;') == [`A`]
	assert numeric_reference_saturation_code_points('&#x41000000000000000041;') == [rune(0xfffd)]
	assert numeric_reference_saturation_code_points('&#18446744073709551681;') == [rune(0xfffd)]
	// The missing semicolon path ends at the same state.
	assert numeric_reference_saturation_code_points('&#x100000041') == [rune(0xfffd)]
}

fn test_overflowing_numeric_character_reference_in_attribute_is_replaced() {
	mut tokenizer := HTMLTokenizer.new('<p title="&#x100000041;&#65;">')
	token := tokenizer.next_token() or { panic('missing start tag') }
	assert token.type_ == .start_tag
	assert (token.raw_attribute('title') or { panic('missing title') }).value == '�A'
}

fn test_in_range_numeric_character_references_still_decode() {
	assert numeric_reference_saturation_code_points('&#65;&#x41;&#x10FFFF;&#1114111;') == [`A`,
		`A`, rune(0x10ffff), rune(0x10ffff)]
	assert numeric_reference_saturation_code_points('&#x110000;&#1114112;') == [rune(0xfffd),
		rune(0xfffd)]
}
