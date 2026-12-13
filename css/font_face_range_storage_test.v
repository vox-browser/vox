module css

import platform

fn test_connected_font_face_reads_parsed_ranges_and_follows_cssom_changes() {
	sheet := parse_css_stylesheet_with_parser('@font-face { font-family: Range Fixture; src: url(fixture.woff2); unicode-range: U+4??, U+1000-10ff; }',
		'https://fonts.invalid/fixture.css')
	rule := sheet.css_rules().rules[0].font_face_rule_ref() or { panic('missing range fixture') }
	mut descriptors := unsafe { &CSSFontFaceDescriptors(rule.descriptors()) }
	mut face := FontFaceObject.create_css_connected(rule)
	first := [UnicodeRange{ start: 0x400, end: 0x4ff }, UnicodeRange{ start: 0x1000, end: 0x10ff }]
	assert face.unicode_range() == 'U+400-4FF, U+1000-10FF'
	assert face.unicode_ranges() == first
	mut parsed := face.parsed_font_face()
	parsed.unicode_ranges_[0].start = 0x410
	assert face.unicode_ranges() == first
	assert face.parsed_font_face().unicode_ranges() == first

	old_ranges := face.unicode_ranges_
	face.set_unicode_range('U+41, U+80-FF')!
	assert face.unicode_range() == 'U+41, U+80-FF'
	assert face.unicode_ranges() == [UnicodeRange{ start: 0x41, end: 0x41 },
		UnicodeRange{ start: 0x80, end: 0xff }]
	assert old_ranges == first
	descriptors.remove_property('unicode-range')!
	assert face.unicode_range() == 'U+0-10FFFF'
	assert face.unicode_ranges() == [UnicodeRange{ start: 0, end: 0x10ffff }]
	assert face.unicode_ranges() == face.parsed_font_face().unicode_ranges()
}

fn test_connected_font_face_supports_text_only_range_descriptors() {
	descriptors := CSSFontFaceDescriptors.create([
		FontFaceDescriptor{ id: .font_family, value: 'Manual' },
		FontFaceDescriptor{ id: .unicode_range, value: 'U+4??, U+10ff' },
	])
	rule := CSSFontFaceRule.create(descriptors)
	face := FontFaceObject.create_css_connected(rule)
	assert face.unicode_range() == 'U+4??, U+10ff'
	assert face.unicode_ranges() == [UnicodeRange{ start: 0x400, end: 0x4ff },
		UnicodeRange{ start: 0x10ff, end: 0x10ff }]
}

fn test_connected_font_face_range_refresh_retires_redundant_parser_allocations() {
	$if prealloc {
		ranges := 'U+20-7E, U+A0-FF, U+100-17F, U+180-24F, U+370-3FF, U+400-52F, U+2000-206F, U+20A0-20CF, U+2100-214F, U+1F300-1F64F'
		sheet := parse_css_stylesheet_with_parser('@font-face { font-family: Range Fixture; src: url(fixture.woff2); unicode-range: ${ranges}; }',
			'https://fonts.invalid/fixture.css')
		rule := sheet.css_rules().rules[0].font_face_rule_ref() or { panic('missing range fixture') }
		mut face := FontFaceObject.create_css_connected(rule)
		before_reparse := platform.thread_arena_usage().used
		for _ in 0 .. 128 {
			assert parse_unicode_ranges(ranges).len == 10
		}
		before_refresh := platform.thread_arena_usage().used
		for _ in 0 .. 128 {
			face.reparse_connected_css_font_face_rule_descriptors()
			assert face.unicode_ranges_.len == 10
		}
		if !reparse_css_font_face_ranges {
			assert platform.thread_arena_usage().used - before_refresh < (before_refresh - before_reparse) / 2
		}
	}
}
