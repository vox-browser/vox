module layout

import html

fn column_constraints_node(root &Node) ?&Node {
	if root.display().is_table_inside() { return root }
	for child in root.children() {
		if found := column_constraints_node(child) { return found }
	}
	return none
}

fn test_table_column_width_is_preferred_except_in_fixed_layout() {
	for mode in ['auto', 'fixed'] {
		mut document := html.parse_document('<!doctype html><style>table{table-layout:${mode};width:100px;border-spacing:0}td{padding:0}</style>' +
			'<table><col style="width:100px;max-width:1px"><col style="width:100px"><tr><td></td><td></td></tr></table>')
		defer { document.finalize() }
		result := run_document_layout(document, 800, 600) or { panic('layout') }
		table := column_constraints_node(result.root) or { panic('table') }
		mut state := result.state
		widths := calculate_table_grid_intrinsic_widths(mut state, table, CSSPixels.new(800))
		assert widths.column_min_widths[0].to_double() == if mode == 'fixed' { 100.0 } else { 0.0 }
		assert widths.column_max_widths[0].to_double() == 100
		assert widths.column_max_widths[1].to_double() == 100
	}
}

fn test_table_column_percentage_status_requires_percentage_width() {
	for mode in ['auto', 'fixed'] {
		mut document := html.parse_document('<!doctype html><style>table{table-layout:${mode};width:200px;border-spacing:0}td{padding:0}</style>' +
			'<table><col style="max-width:50%"><col style="width:0%"><col style="width:40%;max-width:30%"><tr><td></td><td></td><td></td></tr></table>')
		defer { document.finalize() }
		result := run_document_layout(document, 800, 600) or { panic('layout') }
		table := column_constraints_node(result.root) or { panic('table') }
		mut state := result.state
		widths := calculate_table_grid_intrinsic_widths(mut state, table, CSSPixels.new(800))
		assert !widths.has_intrinsic_percentage[0]
		assert widths.has_intrinsic_percentage[1] == (mode == 'fixed')
		assert widths.has_intrinsic_percentage[2]
		assert widths.intrinsic_percentages[2] == 30
	}
}
