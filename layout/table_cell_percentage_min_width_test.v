module layout

import dom
import html

fn pct_min_width_find(root &Node, id string) ?&Node {
	if node := root.dom_node() {
		if element := node.as_element() {
			if element.get_attribute_value('id') == id { return root }
		}
	}
	for child in root.children() {
		if found := pct_min_width_find(child, id) { return found }
	}
	return none
}

// A percentage min-width on a table cell does not contribute to the cell's
// minimum (or maximum) width: with an 800px basis, min-width:50% used to
// resolve to 400px before 47a163a76; now only the 10px content counts.
fn test_table_cell_percentage_min_width_is_not_a_minimum_contribution() {
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}table{border-spacing:0}td{border:0;padding:0}</style><table><tr><td id="cell" style="min-width:50%"><div style="width:10px;height:10px"></div></td></tr></table>')
		document.set_font_rendering_policy(policy)
		result := run_document_layout(document, 800, 600) or { panic('layout') }
		cell := pct_min_width_find(result.root, 'cell') or { panic('cell') }
		mut box := cell.as_box() or { panic('box') }
		mut state := result.state
		box.reset_cached_intrinsic_sizes()
		measures := table_cell_intrinsic_width_measures(mut state, cell, false, false, false,
			CSSPixels.new(800))
		assert measures.outer_min_width.to_double() == 10
		assert measures.outer_max_width.to_double() == 10
		// The laid-out auto table shrinks to the content instead of 400px.
		cell_used := result.used_values_for(cell.as_node_with_style() or { panic('style') }) or {
			panic('used')
		}
		assert cell_used.content_width().to_double() == 10
		document.finalize()
	}
}

// A length min-width still contributes.
fn test_table_cell_length_min_width_still_contributes() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}table{border-spacing:0}td{border:0;padding:0}</style><table><tr><td id="cell" style="min-width:40px"><div style="width:10px;height:10px"></div></td></tr></table>')
	defer { document.finalize() }
	result := run_document_layout(document, 800, 600) or { panic('layout') }
	cell := pct_min_width_find(result.root, 'cell') or { panic('cell') }
	mut box := cell.as_box() or { panic('box') }
	mut state := result.state
	box.reset_cached_intrinsic_sizes()
	measures := table_cell_intrinsic_width_measures(mut state, cell, false, false, false,
		CSSPixels.new(800))
	assert measures.outer_min_width.to_double() == 40
}
