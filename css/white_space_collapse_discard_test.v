module css

import dom

const white_space_discard_ns = 'http://www.w3.org/1999/xhtml'

fn white_space_discard_collapse_for(declarations string) string {
	mut doc := dom.Document.create(dom.url_about_blank())
	doc.set_browsing_context(&dom.BrowsingContext{})
	mut html_el := doc.create_element_ns(white_space_discard_ns, 'html') or { panic(err) }
	mut div := doc.create_element_ns(white_space_discard_ns, 'div') or { panic(err) }
	mut doc_node := unsafe { &dom.Node(doc) }
	doc_node.append_child(html_el.as_node()) or { panic(err) }
	mut html_node := html_el.as_node()
	html_node.append_child(div.as_node()) or { panic(err) }
	add_document_author_style_sheet(doc, 'div { ${declarations} }')
	return computed_value_for(div, .white_space_collapse) or { panic('no white-space-collapse') }
}

fn test_white_space_collapse_discard_is_rejected() {
	assert parse_css_value(ParsingParams{}, 'discard', .white_space_collapse) == none
	assert !property_accepts_keyword_string(.white_space_collapse, 'discard')
	assert white_space_discard_collapse_for('white-space-collapse: preserve; white-space-collapse: discard') == 'preserve'
}

fn test_other_white_space_collapse_keywords_still_parse() {
	for keyword in ['collapse', 'preserve', 'preserve-breaks', 'preserve-spaces', 'break-spaces'] {
		assert parse_css_value(ParsingParams{}, keyword, .white_space_collapse) != none, keyword
		assert property_accepts_keyword_string(.white_space_collapse, keyword), keyword
		assert white_space_discard_collapse_for('white-space-collapse: preserve; white-space-collapse: ${keyword}') == keyword
	}
}
