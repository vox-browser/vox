module css

// A text style value built by layout carries the typed value that reading
// its text would produce; text that does not parse stays text-only.
fn test_text_style_values_carry_the_parsed_typed_value() {
	for property, text in {
		PropertyID.display:            'flex'
		.width:                        '100%'
		.overflow_x:                   'hidden'
		.margin_left:                  '-100%'
		.content_visibility:           'hidden'
	} {
		value := dom_style_value_from_text(property, text)
		assert value.css_text == text
		parsed := parse_css_value_logic(property, text) or { panic(text) }
		assert (value.css_value_handle != unsafe { nil }) == !text_only_layout_style_values, text
		assert style_value_logic_from_dom(property, value) or { panic(text) } == parsed, text
	}
	invalid := dom_style_value_from_text(.display, 'not-a-display')
	assert invalid.css_value_handle == unsafe { nil }
	assert invalid.css_text == 'not-a-display'
}
