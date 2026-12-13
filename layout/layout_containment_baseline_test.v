module layout

import html

fn contained_baseline_node(root &Node, id string) ?&Node {
	if owner := root.dom_node() {
		if element := owner.as_element() { if element.get_attribute_value('id') == id { return root } }
	}
	for child in root.children() { if found := contained_baseline_node(child, id) { return found } }
	return none
}

fn test_layout_containment_synthesizes_a_baseline_at_the_box_edge() {
	for containment in ['contain:layout', 'content-visibility:auto'] {
		for display in ['inline-block', 'inline-flex', 'inline-grid'] {
			mut document := html.parse_document('<!doctype html><style>body{margin:0}#box{display:${display};${containment};width:100px;height:80px;font:16px/20px monospace}</style><div id="box">First<br>Last</div>')
			defer { document.finalize() }
			result := run_document_layout(document, 800, 600) or { panic('layout') }
			node := contained_baseline_node(result.root, 'box') or { panic('box') }
			assert node.has_layout_containment()
			assert layout_box_baseline(result.state, node, .first).to_double() == 80, '${containment} ${display}'
			assert layout_box_baseline(result.state, node, .last).to_double() == 80, '${containment} ${display}'
		}
	}
}
