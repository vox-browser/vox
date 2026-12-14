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
