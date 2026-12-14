module css

import dom

fn test_generated_content_invalidation_obeys_ancestor_and_subject() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html')!
	mut scope := document.create_element_ns('http://www.w3.org/1999/xhtml', 'section')!
	scope.set_attribute_value('class', 'scope')
	mut inside := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	mut outside := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	mut doc := document.as_node()
	doc.append_child(root.as_node())!
	mut parent := root.as_node()
	parent.append_child(scope.as_node())!
	parent.append_child(outside.as_node())!
	mut section := scope.as_node()
	section.append_child(inside.as_node())!
	document.set_needs_full_style_update(false)
	for selector in ['.scope div:after', '.scope > div::before', '.scope div:nth-child(1)', '.scope div'] {
		inside.set_needs_style_update_internal(false)
		outside.set_needs_style_update_internal(false)
		sheet := parse_css_stylesheet_with_parser(selector + ' { content: "x" }', none)
		result := build_invalidation_set_for_stylesheet(sheet)
		invalidate_elements_matching_style_sheet_invalidation(doc, result, none, none)
		assert inside.needs_style_update(), selector
		assert !outside.needs_style_update(), selector
	}
}
