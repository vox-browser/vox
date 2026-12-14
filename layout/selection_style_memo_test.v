module layout

import html

// Every text node of the committed tree, in tree order.
fn selection_memo_text_nodes(root &Node) []&Node {
	mut nodes := []&Node{}
	mut pending := [root]
	for pending.len > 0 {
		node := pending.pop()
		if node.is_text_node() { nodes << node }
		children := node.children()
		for index := children.len - 1; index >= 0; index-- {
			pending << children[index]
		}
	}
	return nodes
}

// A ::selection style shared by one walk of the highlight tree must give
// each node the style a fresh walk gives it: elements styled directly, by an
// ancestor's rule, and not at all, in any order.
fn test_selection_style_memo_matches_fresh_lookups() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0;font:16px/20px sans-serif}
		.styled ::selection{background:#0a0;color:#fff}
		em::selection{background:#00f;text-shadow:1px 1px red}
		.deco::selection{text-decoration:underline;text-decoration-color:#f0f}
	</style><body>
		<p>plain <b>bold</b> text</p>
		<div class="styled"><p>inherited <span>deeper <em>own rule</em></span></p></div>
		<p>after <em>own rule again</em> and <span class="deco">decorated</span> plain</p>
	</body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	result := document_layout_result(document) or { panic('layout') }
	texts := selection_memo_text_nodes(result.root)
	assert texts.len >= 8
	mut memo := SelectionStyleMemo{}
	mut styled := 0
	for round in 0 .. 2 {
		for node in texts {
			fresh := selection_style(node)
			assert selection_style_with_memo(node, mut memo) == fresh, 'round ${round}'
			if fresh.colors_authored || fresh.text_shadows_set || fresh.decoration_set { styled++ }
		}
		// Later lookups walk in reverse order against the filled memo.
		mut reversed := texts.clone()
		reversed.reverse_in_place()
		for node in reversed {
			assert selection_style_with_memo(node, mut memo) == selection_style(node), 'reverse ${round}'
		}
	}
	assert styled > 0
}

fn test_retained_selection_recomputes_stale_fragments_and_respects_owner_changes() {
	mut document := html.parse_document('<!doctype html><style>
		p::selection{color:red;background:black} b::selection{color:blue}
	</style><p>first <b>second</b></p>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	result := document_layout_result(document) or { panic('layout') }
	nodes := selection_memo_text_nodes(result.root)
	assert nodes.len == 2
	first := TextFragment{layout_handle: voidptr(nodes[0])}
	second := TextFragment{layout_handle: voidptr(nodes[1])}
	unbound := TextFragment{selection_style: TextSelectionStyle{decoration: 'underline'}}
	lines := [TextLine{fragments: [first, first]}, TextLine{
		fragments: [first, unbound, second, second, first]
		box_decorations: [second]
	}]
	actual := rebase_retained_inline_lines(lines, 2, 3) or { panic('rebase') }
	a := selection_style(nodes[0])
	b := selection_style(nodes[1])
	assert a != b
	assert actual[0].fragments[1].selection_style == a
	for i, expected in [a, unbound.selection_style, b, b, a] {
		assert actual[1].fragments[i].selection_style == expected
	}
	assert actual[1].box_decorations[0].selection_style == b
	assert !lines[0].fragments[0].selection_style.colors_authored
}

fn test_projected_selection_memo_is_scoped_and_respects_new_styles() {
	mut document := html.parse_document('<!doctype html><style>
		.on::selection{background:red;color:white}
	</style><section id="group"><p>A</p><p>B</p></section>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	mut group := document.get_element_by_id('group') or { panic('group') }
	for enabled in [false, true, false] {
		group.set_attribute_value('class', if enabled { 'on' } else { 'off' })
		document.update_layout(.debugging)
		result := document_layout_result(document) or { panic('layout') }
		texts := selection_memo_text_nodes(result.root)
		assert texts.len == 2
		scope := begin_paint_coordinate_session(result.state)
		assert !result.state.paint_coordinates_.selection_memo.absent.any(it != 0)
		for node in texts {
			mut local := SelectionStyleMemo{}
			actual := projected_selection_style(node, result.state, mut local)
			assert actual == selection_style(node)
			assert actual.colors_authored == enabled
		}
		if !enabled && !local_selection_memo {
			assert result.state.paint_coordinates_.selection_memo.absent.any(it != 0)
		}
		scope.finish()
		assert result.state.paint_coordinates_ == unsafe { nil }
	}
}

fn test_shared_selection_memo_checks_identity_on_slot_collision() {
	mut memo := SelectionStyleMemo{shared: true}
	first := u64(0x1000)
	second := first + 512
	assert selection_ancestor_slot(first) == selection_ancestor_slot(second)
	assert !memo.is_absent(0)
	memo.note_absent(first)
	assert memo.is_absent(first)
	assert !memo.is_absent(second)
	memo.note_absent(second)
	assert !memo.is_absent(first)
	assert memo.is_absent(second)
}
