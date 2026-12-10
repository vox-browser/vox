module layout

import dom
import html

fn deferral_find(root &Node, id string) ?&Node {
	if node := root.dom_node() {
		if element := node.as_element() {
			if element.get_attribute_value('id') == id { return root }
		}
	}
	for child in root.children() {
		if found := deferral_find(child, id) { return found }
	}
	return none
}

fn deferral_layout(markup string, width f64) (&dom.Document, DocumentLayoutResult) {
	mut document := html.parse_document(markup)
	document.set_font_rendering_policy(.chromium)
	result := run_document_layout(document, width, 600) or { panic('layout') }
	return document, result
}

// A table whose max-content width fits takes its columns' max-content widths,
// so its cells' min-content widths are never measured.
fn test_fitting_table_does_not_measure_cell_min_content() {
	mut document, result := deferral_layout('<!doctype html><table id="t"><tr><td id="a">alpha beta gamma</td><td id="b">delta</td></tr><tr><td colspan="2"></td></tr></table>',
		800)
	defer { document.finalize() }
	cell := deferral_find(result.root, 'a') or { panic('cell') }
	mut box := cell.as_box() or { panic('box') }
	assert box.cached_intrinsic_sizes().max_content_width != none
	assert box.cached_intrinsic_sizes().min_content_width == none
	table := deferral_find(result.root, 't') or { panic('table') }
	widths := cached_table_grid_intrinsic_widths(table, table_cached_percentage_basis(table)) or { panic('widths') }
	assert widths.min_deferred
}

// A definite min-width, or a max-width no smaller than the max-content width,
// does not need them either. A smaller max-width does.
fn test_definite_min_and_max_widths_keep_min_content_deferred() {
	for style, deferred in {
		'width:85%;min-width:300px': true
		'max-width:700px':           true
		'max-width:40px':            false
	} {
		mut document, result := deferral_layout('<!doctype html><table id="t" style="${style}"><tr><td id="a">alpha beta gamma</td><td>delta</td></tr></table>',
			800)
		cell := deferral_find(result.root, 'a') or { panic('cell') }
		mut box := cell.as_box() or { panic('box') }
		assert (box.cached_intrinsic_sizes().min_content_width == none) == deferred, style
		document.finalize()
	}
}

// A table wider than its container still measures them, and the deferred
// measures agree with the eager ones in every max-content field.
fn test_deferred_measures_match_eager_measures() {
	mut document, result := deferral_layout('<!doctype html><table id="t"><tr><td id="a">alpha beta gamma delta epsilon zeta eta theta</td><td>iota kappa</td></tr></table>',
		120)
	defer { document.finalize() }
	cell := deferral_find(result.root, 'a') or { panic('cell') }
	mut box := cell.as_box() or { panic('box') }
	assert box.cached_intrinsic_sizes().min_content_width != none
	table := deferral_find(result.root, 't') or { panic('table') }
	mut state := result.state
	basis := table_cached_percentage_basis(table)
	deferred := compute_table_grid_intrinsic_widths(mut state, table, basis, true)
	assert deferred.min_deferred
	eager := compute_table_grid_intrinsic_widths(mut state, table, basis, false)
	assert !eager.min_deferred
	assert deferred.grid_max == eager.grid_max
	assert deferred.column_max_widths == eager.column_max_widths
	assert eager.grid_min.raw_value() <= eager.grid_max.raw_value()
	ensured := ensure_table_grid_min_widths(mut state, table, deferred)
	assert !ensured.min_deferred
	assert ensured.grid_min == eager.grid_min
	assert ensured.column_min_widths == eager.column_min_widths
}

// A spanning cell with content, or a percentage cell, makes min-content
// widths affect the columns; those tables measure them up front.
fn test_spanning_content_and_percentages_measure_eagerly() {
	for markup in ['<table id="t"><tr><td colspan="2">wide spanning text</td></tr><tr><td>a</td><td>b</td></tr></table>',
		'<table id="t"><tr><td style="width:50%">alpha</td><td>beta</td></tr></table>',
		'<table id="t"><tr><td style="max-width:40px">alpha</td><td>beta</td></tr></table>'] {
		mut document, result := deferral_layout('<!doctype html>${markup}', 800)
		table := deferral_find(result.root, 't') or { panic('table') }
		mut state := result.state
		widths := compute_table_grid_intrinsic_widths(mut state, table, table_cached_percentage_basis(table),
			true)
		assert !widths.min_deferred, markup
		document.finalize()
	}
}

fn table_cached_percentage_basis(table &Node) CSSPixels {
	mut box := table.as_box() or { return CSSPixels.new(0) }
	if widths := box.cached_intrinsic_sizes().table_grid_width_measures {
		return widths.percentage_basis
	}
	return CSSPixels.new(0)
}
