module layout

import dom
import html

fn first_row_constraint_widths(source string, policy dom.FontRenderingPolicy, ids []string) []f64 {
	mut document := html.parse_document(source)
	document.set_font_rendering_policy(policy)
	result := run_document_layout(document, 800, 600) or { panic('layout') }
	mut widths := []f64{}
	for id in ids {
		element := document.get_element_by_id(id) or { panic(id) }
		bridge := element.as_node().layout_node() or { panic('bridge') }
		node := unsafe { &Node(bridge.layout_handle) }
		used := result.used_values_for(node.as_node_with_style() or { panic('style') }) or {
			panic('used')
		}
		widths << used.content_width().to_double()
	}
	document.finalize()
	return widths
}

// table-layout:fixed: only first-row cells size the columns. The second
// row's width:106px cell must not mark column 0 as length-constrained, so
// the first-row 20% cell keeps 20% of 500px. Before febc80b4a the later-row
// length constrained the column, whose fixed-mode maximum (0 for a
// percentage cell) then replaced the percentage guess: the heading column
// collapsed to 0 and column 1 received all 500px (amazon.co.uk row headings).
fn test_fixed_table_later_row_length_does_not_constrain_percentage_column() {
	source := '<!doctype html><style>body{margin:0}table{width:500px;border-spacing:0;table-layout:fixed}td{border:0;padding:0}</style><table><tr><td id="heading" style="width:20%">Heading</td><td id="value">Value</td></tr><tr><td id="later" style="width:106px">Later</td><td>Other</td></tr></table>'
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		widths := first_row_constraint_widths(source, policy, ['heading', 'value', 'later'])
		assert widths == [100.0, 400.0, 100.0]
	}
}

// A spanning cell's length width no longer constrains its first column in
// any layout mode. Here the colspan=2 width:100px cell used to constrain
// column 0, which then took no excess: the auto table split 400px as 50/350.
// Now both unconstrained 50px columns share the excess equally (200/200).
fn test_spanning_cell_length_does_not_constrain_its_first_column() {
	source := '<!doctype html><style>body{margin:0}table{width:400px;border-spacing:0}td{border:0;padding:0}</style><table><tr><td colspan="2" style="width:100px"></td></tr><tr><td id="a"><div style="width:50px;height:10px"></div></td><td id="b"><div style="width:50px;height:10px"></div></td></tr></table>'
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		widths := first_row_constraint_widths(source, policy, ['a', 'b'])
		assert widths == [200.0, 200.0]
	}
}
