module dom

fn test_accessible_aria_label_preserves_non_html_whitespace() {
	mut document := Document.create(url_about_blank())
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'button') or { panic(err) }
	for label in ['\v', '\u00a0', ' \v\t'] {
		element.set_attribute_value('aria-label', label)
		assert element.as_node().accessible_name(document, .yes)! == label.trim('\t\n\x0c\r ')
	}
	element.set_attribute_value('title', 'fallback')
	element.set_attribute_value('aria-label', ' \t\n\x0c\r')
	assert element.as_node().accessible_name(document, .yes)! == 'fallback'
}
