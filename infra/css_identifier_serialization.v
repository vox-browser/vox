// CSSOM identifier serialization shared by CSS and generated view-transition rules.
// Keeping it below DOM avoids a CSS/DOM/view-transition import cycle.
module infra

import strings

pub fn serialize_css_identifier(ident string) string {
	// Ordinary ASCII identifiers need no escaping. Retain the immutable
	// input instead of constructing a rune array and copying it to a builder.
	if css_identifier_serializes_verbatim(ident) {
		return ident
	}
	mut builder := strings.new_builder(ident.len)
	runes := ident.runes()
	first_character := if runes.len == 0 { rune(0) } else { runes[0] }
	for index, character in runes {
		code_point := u32(character)
		if code_point == 0 {
			builder.write_rune(rune(0xfffd))
			continue
		}
		if (code_point >= 0x0001 && code_point <= 0x001f) || code_point == 0x007f {
			builder.write_string('\\${code_point:x} ')
			continue
		}
		if index == 0 && character >= `0` && character <= `9` {
			builder.write_string('\\${code_point:x} ')
			continue
		}
		if index == 1 && first_character == `-` && character >= `0` && character <= `9` {
			builder.write_string('\\${code_point:x} ')
			continue
		}
		if index == 0 && character == `-` && runes.len == 1 {
			builder.write_u8(`\\`)
			builder.write_rune(character)
			continue
		}
		if code_point >= 0x0080 || character == `-` || character == `_` || (character >= `0` && character <= `9`) || (character >= `A` && character <= `Z`) || (character >= `a` && character <= `z`) {
			builder.write_rune(character)
			continue
		}
		builder.write_u8(`\\`)
		builder.write_rune(character)
	}
	return builder.str()
}

pub fn css_identifier_serializes_verbatim(ident string) bool {
	if ident.len == 0 {
		return true
	}
	first := ident[0]
	if first >= `0` && first <= `9` {
		return false
	}
	if first == `-` && (ident.len == 1 || (ident[1] >= `0` && ident[1] <= `9`)) {
		return false
	}
	for character in ident {
		if character != `-` && character != `_` && !(character >= `0` && character <= `9`)
			&& !(character >= `A` && character <= `Z`)
			&& !(character >= `a` && character <= `z`) {
			return false
		}
	}
	return true
}
