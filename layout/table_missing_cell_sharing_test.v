module layout

import html

fn missing_cell_rows(node &Node, mut rows [][]&Node) {
	if node.display().is_table_row() {
		mut missing := []&Node{}
		for child in node.children() {
			if child.is_missing_table_cell() { missing << child }
		}
		rows << missing
	}
	for child in node.children() {
		missing_cell_rows(child, mut rows)
	}
}

// The missing cells of one row share its first missing cell's resolved
// values; each row resolves its own.
fn test_missing_cells_of_a_row_share_resolved_values() {
	mut document := html.parse_document('<!doctype html><table><tr><td>a</td><td>b</td><td>c</td></tr><tr style="height:5px"></tr><tr><td>d</td></tr><tr></tr></table>')
	defer { document.finalize() }
	result := run_document_layout(document, 800, 600) or { panic('layout') }
	mut rows := [][]&Node{}
	missing_cell_rows(result.root, mut rows)
	assert rows.map(it.len) == [0, 3, 2, 3]
	mut firsts := []voidptr{}
	for missing in rows {
		if missing.len == 0 { continue }
		first := missing[0].as_node_with_style() or { panic('style') }
		firsts << voidptr(first.computed_values_)
		for cell in missing {
			styled := cell.as_node_with_style() or { panic('style') }
			assert voidptr(styled.computed_values_) == voidptr(first.computed_values_)
			assert cell.computed_values().vertical_align() == .middle
			assert cell.display().is_table_cell()
		}
	}
	assert firsts.len == 3
	assert firsts[0] != firsts[1] && firsts[1] != firsts[2] && firsts[0] != firsts[2]
}
