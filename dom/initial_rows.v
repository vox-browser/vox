module dom

// Limit both walks at the same sibling for the first viewport only. The DOM,
// including selector and ID indexes, always contains the entire table.
pub fn (mut d Document) defer_initial_rows_from(row &Node) {
	if d.layout_root != unsafe { nil } || voidptr(row.document()) != voidptr(&d) { return }
	d.initial_row_boundary = unsafe { row }
	d.initial_row_version = d.dom_tree_version
	d.initial_rows_shown = false
}

@[inline]
pub fn (d &Document) initial_row_boundary() &Node {
	return d.initial_row_boundary
}

// Invalidate the smaller grid before extending an unpainted prefix.
pub fn (mut d Document) extend_initial_rows_to(row &Node) bool {
	if d.initial_row_boundary == unsafe { nil } || d.initial_rows_shown
		|| d.initial_row_version != d.dom_tree_version
		|| voidptr(row) == voidptr(d.initial_row_boundary)
		|| voidptr(row.document()) != voidptr(&d) {
		return false
	}
	d.finish_initial_rows()
	d.initial_row_boundary = unsafe { row }
	return true
}

pub fn (mut d Document) did_paint_initial_rows() bool {
	if d.initial_row_boundary == unsafe { nil } || d.initial_rows_shown { return false }
	d.initial_rows_shown = true
	return true
}

pub fn (mut d Document) resume_initial_rows() bool {
	return d.initial_rows_shown && d.finish_initial_rows()
}

// A synchronous layout consumer can arrive before the next frame. Restore
// the complete cascade and rebuild the shared table grid before answering.
pub fn (mut d Document) finish_initial_rows() bool {
	if d.initial_row_boundary == unsafe { nil } { return false }
	d.initial_row_boundary = unsafe { nil }
	d.initial_rows_shown = false
	d.set_needs_full_style_update(true)
	d.set_needs_full_layout_tree_update(true)
	d.invalidate_display_list()
	return true
}
