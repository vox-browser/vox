module editing

import dom

// Joining paragraphs records each block's white-space longhands and restores
// them as a white-space value. break-spaces used to map to none, so it was
// dropped from the moved paragraph.
fn test_resolved_break_spaces_maps_back_to_the_white_space_value() {
	assert ResolvedWhiteSpace{'break-spaces', 'wrap'}.white_space_value()? == 'break-spaces'
	assert ResolvedWhiteSpace{'break-spaces', 'nowrap'}.white_space_value() == none
	assert ResolvedWhiteSpace{'break-spaces', 'wrap'}.preserves_line_breaks()
	// Existing mappings are unchanged.
	assert ResolvedWhiteSpace{'preserve', 'wrap'}.white_space_value()? == 'pre-wrap'
	assert ResolvedWhiteSpace{'preserve', 'nowrap'}.white_space_value()? == 'pre'
	assert ResolvedWhiteSpace{'preserve-breaks', 'wrap'}.white_space_value()? == 'pre-line'
	assert ResolvedWhiteSpace{'collapse', 'wrap'}.white_space_value()? == 'normal'
	assert ResolvedWhiteSpace{'preserve-spaces', 'wrap'}.white_space_value() == none
}

fn break_spaces_styled_text(mut document dom.Document, style string) &dom.Node {
	mut body := document.body() or { panic('missing body') }
	mut container := document.create_element('div') or { panic(err) }
	container.set_attribute_value('style', style)
	text := document.create_text_node('a  b').as_node()
	mut container_node := container.as_node()
	container_node.append_child(text) or { panic(err) }
	mut body_node := unsafe { &dom.Node(body) }
	body_node.append_child(container_node) or { panic(err) }
	return text
}

// Whitespace canonicalization must not collapse spaces whose parent
// preserves them, including white-space: break-spaces and
// white-space-collapse: preserve-spaces.
fn test_parent_preserving_white_space_includes_break_spaces_and_preserve_spaces() {
	mut document := dom.Document.create(dom.URL{ value: 'https://editing.test/' })
	defer { document.finalize() }
	// Resolved style is only computed with a browsing context.
	document.set_browsing_context(&dom.BrowsingContext{})
	document.populate_with_html_head_and_body() or { panic(err) }
	break_spaces := break_spaces_styled_text(mut document, 'white-space: break-spaces')
	preserve_spaces := break_spaces_styled_text(mut document, 'white-space-collapse: preserve-spaces')
	pre_wrap := break_spaces_styled_text(mut document, 'white-space: pre-wrap')
	normal := break_spaces_styled_text(mut document, 'white-space: normal')
	pre_line := break_spaces_styled_text(mut document, 'white-space: pre-line')

	assert resolved_keyword(break_spaces, 'white-space-collapse')? == 'break-spaces'
	assert resolved_keyword(preserve_spaces, 'white-space-collapse')? == 'preserve-spaces'
	assert editing_parent_preserves_white_space(break_spaces)
	assert editing_parent_preserves_white_space(preserve_spaces)
	assert editing_parent_preserves_white_space(pre_wrap)
	assert !editing_parent_preserves_white_space(normal)
	assert !editing_parent_preserves_white_space(pre_line)
}
