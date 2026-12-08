module css

import dom

fn test_empty_table_background_attributes_do_not_map_to_the_document() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/page'})
	for tag in ['body', 'table', 'thead', 'tbody', 'tfoot', 'tr', 'td', 'th'] {
		mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', tag) or { panic(err) }
		element.set_attribute_value('background', '')
		mut empty := CascadedProperties.new()
		apply_html_presentational_hints_to_cascade(mut empty, element)
		assert empty.property(.background_image) == none
		element.set_attribute_value('background', 'tile.png')
		mut nonempty := CascadedProperties.new()
		apply_html_presentational_hints_to_cascade(mut nonempty, element)
		assert nonempty.property(.background_image) != none
	}
}
