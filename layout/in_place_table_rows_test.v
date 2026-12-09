module layout

import dom
import html
import os

fn in_place_rows_handle(document &dom.Document, id string) voidptr {
	element := document.get_element_by_id(id) or { panic(id) }
	node := element.as_node()
	mirror := node.unsafe_layout_node() or { panic('no box for ${id}') }
	return mirror.real_layout_handle()
}

fn in_place_rows_have_box(document &dom.Document, id string) bool {
	element := document.get_element_by_id(id) or { panic(id) }
	mirror := element.as_node().unsafe_layout_node() or { return false }
	return mirror.real_layout_handle() != unsafe { nil }
}

fn in_place_rows_matches_full_rebuild(mut document dom.Document, label string) {
	before := (document.record_display_list() or { panic('paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	assert (document.record_display_list() or { panic('full paint') }).dump() == before, label
}

// The grid row of a cell's box in the committed layout.
fn in_place_rows_cell_row(document &dom.Document, id string) int {
	result := document_layout_result(document) or { panic('layout') }
	box := unsafe { &Node(in_place_rows_handle(document, id)) }
	styled := box.as_node_with_style() or { panic('styled ${id}') }
	used := result.used_values_for(styled) or { panic('used ${id}') }
	coordinates := used.table_cell_coordinates() or { panic('coordinates ${id}') }
	return coordinates.row_index
}

fn in_place_rows_set_class(mut document dom.Document, id string, class string) {
	mut element := document.get_element_by_id(id) or { panic(id) }
	element.set_attribute_value('class', class)
}

// A comment thread laid out as table rows (Hacker News): each row holds one
// cell with a nested table, and collapsing a comment hides the following rows
// and the comment's own text.
fn in_place_rows_thread_document() &dom.Document {
	mut rows := ''
	for index in 0 .. 6 {
		rows += '<tr id="r${index}" class="c"><td id="c${index}"><table><tr><td class="ind" style="width:${index * 10}px"></td>
			<td class="default"><span id="h${index}">head ${index}</span>
			<div id="t${index}" class="comment">comment text ${index}</div></td></tr></table></td></tr>\n'
	}
	return html.parse_document('<!doctype html><style>
		body{margin:0;font:16px/20px sans-serif}
		td{padding:1px}
		.noshow{display:none}
	</style><body><p id="intro">intro</p><table id="tree">${rows}</table><p id="tail">tail</p></body>')
}

// Hiding and showing rows updates the row group's row list in place: the
// table, the other rows and the content after it keep their boxes, and the
// paint matches a complete rebuild. A cell's child list (the hidden comment
// text) updates in place too.
fn test_row_group_rows_update_in_place() {
	mut document := in_place_rows_thread_document()
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 600)
	enabled := os.getenv('VOX_DISABLE_IN_PLACE_TREE_UPDATE') == ''
		&& os.getenv('VOX_DISABLE_IN_PLACE_TABLES') == ''
		&& os.getenv('VOX_DISABLE_IN_PLACE_TABLE_LISTS') == ''
	for step in ['collapse', 'expand', 'cell-only', 'cell-back'] {
		kept_table := in_place_rows_handle(document, 'tree')
		kept_row := in_place_rows_handle(document, 'r5')
		kept_tail := in_place_rows_handle(document, 'tail')
		updated_before, declined_before := in_place_tree_update_statistics()
		reused_before := incremental_layout_reused_subtree_count()
		match step {
			'collapse' {
				in_place_rows_set_class(mut document, 't0', 'comment noshow')
				for index in 1 .. 4 {
					in_place_rows_set_class(mut document, 'r${index}', 'c noshow')
				}
			}
			'expand' {
				in_place_rows_set_class(mut document, 't0', 'comment')
				for index in 1 .. 4 {
					in_place_rows_set_class(mut document, 'r${index}', 'c')
				}
			}
			'cell-only' {
				in_place_rows_set_class(mut document, 't4', 'comment noshow')
			}
			else {
				in_place_rows_set_class(mut document, 't4', 'comment')
			}
		}
		document.update_layout(.debugging)
		updated_after, declined_after := in_place_tree_update_statistics()
		if enabled {
			assert updated_after == updated_before + 1, step
			assert declined_after == declined_before, step
			assert in_place_rows_handle(document, 'tree') == kept_table, step
			assert in_place_rows_handle(document, 'r5') == kept_row, step
			assert in_place_rows_handle(document, 'tail') == kept_tail, step
		}
		if step == 'collapse' {
			assert !in_place_rows_have_box(document, 'r2'), step
			assert !in_place_rows_have_box(document, 't0'), step
			// The rows below the hidden ones moved up in the grid; their cells'
			// content is restored, with the cells' new grid rows.
			assert in_place_rows_cell_row(document, 'c4') == 1, step
			assert in_place_rows_cell_row(document, 'c5') == 2, step
			if enabled && os.getenv('VOX_TABLE_CELL_COORDINATES_AS_LAYOUT_INPUT') == ''
				&& os.getenv('VOX_DISABLE_INCREMENTAL_LAYOUT') == '' {
				assert incremental_layout_reused_subtree_count() >= reused_before + 2, step
			}
		}
		if step == 'expand' {
			assert in_place_rows_have_box(document, 'r2'), step
			assert in_place_rows_have_box(document, 't0'), step
			assert in_place_rows_cell_row(document, 'c5') == 5, step
		}
		in_place_rows_matches_full_rebuild(mut document, step)
	}
}

// Rows whose removal or return changes the table's missing cells (rows with
// different cell counts) or that span rows are rebuilt with their table as
// before, and still match a complete rebuild.
fn test_row_group_changes_affecting_missing_cells_rebuild_the_table() {
	for markup in [
		'<tr id="a"><td>a</td><td>a2</td><td>a3</td></tr><tr id="b"><td>b</td></tr><tr id="c"><td>c</td><td>c2</td></tr>',
		'<tr id="a"><td rowspan="2">a</td><td>a2</td></tr><tr id="b"><td>b</td></tr><tr id="c"><td>c</td><td>c2</td></tr>',
	] {
		mut document := html.parse_document('<!doctype html><style>
			body{margin:0;font:16px/20px sans-serif}
			td{border:1px solid;padding:2px}
			.noshow{display:none}
		</style><body><table id="t">${markup}</table><p id="tail">tail</p></body>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 400, 300)
		for step in ['hide-a', 'show-a', 'hide-c', 'show-c'] {
			id := step.all_after('-')
			class := if step.starts_with('hide') { 'noshow' } else { '' }
			in_place_rows_set_class(mut document, id, class)
			document.update_layout(.debugging)
			assert in_place_rows_have_box(document, id) == !step.starts_with('hide'), '${markup} ${step}'
			in_place_rows_matches_full_rebuild(mut document, '${markup} ${step}')
		}
	}
}
