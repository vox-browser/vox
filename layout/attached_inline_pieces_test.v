module layout

import html

// A committed attachment hands its inline box pieces to the projection of the
// same layout state; they equal the pieces the projection would compute.
fn test_attached_inline_pieces_equal_computed_pieces() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0;font:16px/20px sans-serif;width:180px}
		a{background:#fc0;padding:2px;border-radius:3px}
		span{border:1px solid}
	</style><body>
		<p>text <a href="#a">a link that wraps across several lines here</a> and <span>a bordered <i>nested</i> span</span>.</p>
		<p>only text in this paragraph</p>
	</body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	result := document_layout_result(document) or { panic('layout') }
	state := result.state
	_ = attach_dom_layout_tree(result.root, state, false, false, unsafe { nil })
	defer { release_attached_inline_pieces() }
	handoff := attached_inline_pieces
	assert handoff != unsafe { nil }
	assert handoff.state == voidptr(state)
	mut compared := 0
	for key, pieces in handoff.pieces {
		container := unsafe { &Node(voidptr(key)) }
		styled := container.as_node_with_style() or { panic('container') }
		used := state.try_get(styled) or { panic('used') }
		fresh := compute_inline_box_pieces(container, used, state)
		assert pieces.len == fresh.len
		for index, piece in pieces {
			assert voidptr(piece.node) == voidptr(fresh[index].node)
			assert piece.line_index == fresh[index].line_index
			assert piece.border_box_rect == fresh[index].border_box_rect
		}
		assert container_inline_box_pieces(container, used, state).len == fresh.len
		compared++
	}
	assert compared > 0
}
