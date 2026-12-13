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

	commit_line_clamp_edges(mut state, root)
	assert used.clip_decided_by_parent() == none
	assert used.line_boxes_are_shared_
	assert used.line_boxes.data == lines.data
}
