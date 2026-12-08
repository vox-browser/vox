module layout

import html
import math

fn rtl_anchor_text_node(root &Node) ?&Node {
	if node := root.dom_node() {
		if element := node.as_element() {
			if element.get_attribute_value('id') == 'target' { return root }
		}
	}
	for child in root.children() {
		if found := rtl_anchor_text_node(child) { return found }
	}
	return none
}

fn rtl_anchor_text_left(direction string, anchor string) f64 {
	mut document := html.parse_document('<!doctype html><svg width="400" height="100">' +
		'<text id="target" x="200" y="50" direction="${direction}" text-anchor="${anchor}">OOO</text></svg>')
	defer { document.finalize() }
	result := run_document_layout(document, 800, 600) or { panic('layout failed') }
	node := rtl_anchor_text_node(result.root) or { panic('missing text') }
	styled := node.as_node_with_style() or { panic('missing style') }
	used := result.used_values_for(styled) or { panic('missing used values') }
	path := used.computed_svg_path() or { panic('missing path') }
	return (svg_path_bounds(path) or { panic('missing bounds') }).x
}

fn test_svg_text_anchor_start_and_end_follow_direction() {
	assert math.abs(rtl_anchor_text_left('rtl', 'start') - rtl_anchor_text_left('ltr', 'end')) < 0.05
	assert math.abs(rtl_anchor_text_left('rtl', 'end') - rtl_anchor_text_left('ltr', 'start')) < 0.05
	assert math.abs(rtl_anchor_text_left('rtl', 'middle') - rtl_anchor_text_left('ltr', 'middle')) < 0.05
	assert rtl_anchor_text_left('rtl', 'start') < rtl_anchor_text_left('rtl', 'end')
}
