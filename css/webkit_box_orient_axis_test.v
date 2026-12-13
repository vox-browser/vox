module css

fn test_webkit_box_orient_axis_aliases_are_canonical_keywords() {
	for source, expected in {'block-axis': 'vertical', 'inline-axis': 'horizontal',
		'BLOCK-AXIS': 'vertical', 'InLiNe-AxIs': 'horizontal'} {
		value := parse_css_value_logic(.webkit_box_orient, source) or { panic(source) }
		assert value.serialize(.normal) == expected
		mut declaration := CSSStyleProperties.create()
		declaration.set_property('-webkit-box-orient', source, '')!
		assert declaration.get_property_value('-webkit-box-orient') == expected
	}
	assert parse_css_value_logic(.webkit_box_orient, 'block-axis inline-axis') == none
	assert parse_css_value_logic(.display, 'block-axis') == none
	assert parse_css_value_logic(.writing_mode, 'inline-axis') == none
}
