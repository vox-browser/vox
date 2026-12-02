module css

import dom

const empty_forgiving_ns = 'http://www.w3.org/1999/xhtml'

fn empty_forgiving_display_for(css_text string) string {
	mut doc := dom.Document.create(dom.url_about_blank())
	doc.set_browsing_context(&dom.BrowsingContext{})
	mut html_el := doc.create_element_ns(empty_forgiving_ns, 'html') or { panic(err) }
	mut div := doc.create_element_ns(empty_forgiving_ns, 'div') or { panic(err) }
	mut doc_node := unsafe { &dom.Node(doc) }
	doc_node.append_child(html_el.as_node()) or { panic(err) }
	mut html_node := html_el.as_node()
	html_node.append_child(div.as_node()) or { panic(err) }
	add_document_author_style_sheet(doc, css_text)
	return computed_value_for(div, .display) or { panic('no display') }
}

fn test_empty_is_and_where_are_valid_selectors() {
	assert parse_selector_with_parser(':is()', map[string]bool{}) != none
	assert parse_selector_with_parser(':where()', map[string]bool{}) != none
	assert parse_selector_with_parser('div:is( )', map[string]bool{}) != none
	assert parse_selector_with_parser(':not()', map[string]bool{}) == none
}

fn test_empty_forgiving_lists_keep_their_rule_and_match_nothing() {
	mut doc := dom.Document.create(dom.url_about_blank())
	div := doc.create_element_ns(empty_forgiving_ns, 'div') or { panic(err) }
	assert !element_matches_selector(div, ':is()')
	assert !element_matches_selector(div, ':where()')
	assert !element_matches_selector(div, 'div:is()')

	// An invalid complex selector drops the whole rule, so these lists show
	// whether the empty pseudo-class was accepted.
	assert empty_forgiving_display_for('div, :is() { display: none }') == 'none'
	assert empty_forgiving_display_for('div, :where() { display: none }') == 'none'
	assert empty_forgiving_display_for('div, :not() { display: none }') == 'block'
	// Valid, but the empty list matches nothing.
	assert empty_forgiving_display_for('div:is() { display: none }') == 'block'
	assert empty_forgiving_display_for('div:where() { display: none }') == 'block'
}
