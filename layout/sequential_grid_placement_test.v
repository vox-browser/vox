module layout

import html

fn test_sequential_grid_flow_respects_order_and_physical_axes() {
	for rules, expected in {
		'grid-auto-flow:row dense': '0,20'
		'grid-auto-flow:column dense': '30,0'
		'writing-mode:vertical-lr': '20,0'
		'grid-template-columns:none;grid-auto-columns:30px': '0,40'
	} {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}section{display:grid;width:120px;height:120px;grid-template-columns:30px 30px;grid-template-rows:20px 20px;grid-auto-rows:20px;${rules}}</style><section><div id="last" style="order:1"></div><div></div><div style="position:absolute"></div><div></div></section>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 800, 600)
		item := document.get_element_by_id('last') or { panic('last') }
		rect := item.get_bounding_client_rect()
		assert '${int(rect.x)},${int(rect.y)}' == expected, rules
	}
}

fn test_sequential_grid_rejects_late_span_or_definite_cell() {
	for rules in ['grid-column:span 2', 'grid-column:1;grid-row:2'] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}section{display:grid;grid-template-columns:30px 30px;grid-auto-rows:20px}</style><section id="grid"><div></div><div id="last" style="${rules}"></div></section>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 800, 600)
		element := document.get_element_by_id('grid') or { panic('grid') }
		node := unsafe { &Node(element.as_node().unsafe_layout_node()?.real_layout_handle()) }
		items := ordered_grid_items(node)
		assert items.len == 2
		assert sequential_grid_placement(items, 3, false) == none
		last := document.get_element_by_id('last') or { panic('last') }
		assert int(last.get_bounding_client_rect().y) == 20
	}
}
