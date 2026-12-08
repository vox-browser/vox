module css

import dom

fn test_cellspacing_is_a_non_negative_integer_pixel_length() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut table := document.create_element_ns('http://www.w3.org/1999/xhtml', 'table') or { panic(err) }
	for source, expected in {'10%': '10px', '3.5': '3px', '+7px': '7px', '-00': '0px'} {
		table.set_attribute_value('cellspacing', source)
		mut properties := CascadedProperties.new()
		apply_html_presentational_hints_to_cascade(mut properties, table)
		assert properties.property(.border_spacing)?.css_text == expected
	}
	for source in ['', '-03', 'x10', '4294967296'] {
		table.set_attribute_value('cellspacing', source)
		mut properties := CascadedProperties.new()
		apply_html_presentational_hints_to_cascade(mut properties, table)
		assert properties.property(.border_spacing) == none
	}
}
