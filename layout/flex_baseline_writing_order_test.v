module layout

import html

fn flex_writing_order_node(root &Node, id string) ?&Node {
	if owner := root.dom_node() {
		if element := owner.as_element() { if element.get_attribute_value('id') == id { return root } }
	}
	for child in root.children() { if found := flex_writing_order_node(child, id) { return found } }
	return none
}

fn test_flex_baseline_item_follows_writing_direction_even_when_reversed() {
	for direction in ['ltr', 'rtl'] {
		for flex_direction in ['row', 'row-reverse'] {
			mut document := html.parse_document('<!doctype html><style>body{margin:0}#flex{display:flex;width:100px;direction:${direction};flex-direction:${flex_direction};align-items:flex-start}#flex>div{width:10px;flex:none}</style><div id="flex"><div style="height:10px"></div><div style="height:30px"></div></div>')
			defer { document.finalize() }
			result := run_document_layout(document, 800, 600) or { panic('layout') }
			node := flex_writing_order_node(result.root, 'flex') or { panic('flex') }
			first := layout_box_baseline(result.state, node, .first).to_double()
			last := layout_box_baseline(result.state, node, .last).to_double()
			assert first == if flex_direction == 'row' { 10.0 } else { 30.0 }, '${direction} ${flex_direction}: ${first}'
			assert last == if flex_direction == 'row' { 30.0 } else { 10.0 }, '${direction} ${flex_direction}: ${last}'
		}
	}
}
