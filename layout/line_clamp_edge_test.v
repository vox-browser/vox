module layout

import css
import dom

fn test_line_clamp_commit_preserves_borrowed_line_boxes_when_clearing_a_clip() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	container := BlockContainer.new(document, none, css.ComputedProperties.new())
	root := unsafe { &Node(container) }
	assign_layout_indexes(root)
	styled := root.as_node_with_style() or { panic('styled block') }
	mut state := LayoutState.new()
	mut used := state.get(styled)
	lines := [LineBox{fragments_: [LineBoxFragment{inline_length_: CSSPixels.new(17)}]}]
	used.borrow_retained_line_boxes(lines)
	used.set_clip_decided_by_parent(css.CSSPixelRect.new(0, 0, 20, 20))

	assert needs_line_clamp_commit(state)
	commit_line_clamp_edges(mut state, root)
	assert used.clip_decided_by_parent() == none
	assert !needs_line_clamp_commit(state)
	assert used.line_boxes_are_shared_
	assert used.line_boxes.data == lines.data
}

fn test_line_clamp_commit_detects_flags_after_empty_pages() {
	mut state := LayoutState.new()
	assert !needs_line_clamp_commit(state)
	mut page := UsedValuesPage.new()
	state.used_values_store.pages = [unsafe { &UsedValuesPage(nil) }, page]
	mut used := &UsedValues{}
	page.entries[layout_state_page_size - 1] = voidptr(used)
	assert !needs_line_clamp_commit(state)
	used.set_has_line_clamp_point(true)
	assert needs_line_clamp_commit(state)
	used.set_has_line_clamp_point(false)
	assert !needs_line_clamp_commit(state)
	used.set_invisible_for_line_clamp(true)
	used.set_clip_decided_by_parent(none)
	assert needs_line_clamp_commit(state)
	used.set_invisible_for_line_clamp(false)
	assert !needs_line_clamp_commit(state)
}
