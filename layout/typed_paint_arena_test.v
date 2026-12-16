module layout

import html
import dom
import platform

struct PaintArenaReferenceFrame {
	node &Node
	box &BlockBox
}

fn test_direct_paint_slots_match_uncached_projection_and_replace_empty_outputs() {
	mut document := html.parse_document('<!doctype html><section style="overflow:hidden;width:180px"><p>Several <strong>words</strong> on a line.</p></section><div style="border:2px solid blue;padding:3px">ordinary</div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	result := document_layout_result(document)?
	root := result.root.first_child()?
	prepare_retained_block_paint_owners(result.state, document)
	for entry in typed_paint_arena_plan(root, result.state) {
		mut output := BlockBox{x:999, opacity:0.25, visible:false, children:[BlockBox{tag_name:'stale'}]}
		fill_block_box_from_typed_layout_shallow(entry.node, result.state, [6]f64{}, mut output)
		expected := uncached_block_box_from_typed_layout_shallow(entry.node, result.state, [6]f64{})
		assert retained_paint_payload_equal(output, expected)
	}
	// Missing layout values and unstyled nodes must overwrite the complete
	// destination too, rather than leave geometry from the previous record.
	mut state := LayoutState.new()
	mut empty := BlockBox{x:999, opacity:0.25, visible:false}
	fill_block_box_from_typed_layout_shallow(root, state, [6]f64{}, mut empty)
	assert retained_paint_payload_equal(empty, BlockBox{})
	unstyled := &Node{document_:document}
	fill_block_box_from_typed_layout_shallow(unstyled, state, [6]f64{}, mut empty)
	assert retained_paint_payload_equal(empty, BlockBox{})
}

// The former per-parent allocator is an independent construction oracle.
fn paint_arena_reference_tree(node &Node, state &LayoutState, transform [6]f64) BlockBox {
	mut root := block_box_from_typed_layout_shallow(node, state, transform)
	mut queue := [PaintArenaReferenceFrame{node: node, box: &root}]
	mut index := 0
	for index < queue.len {
		entry := queue[index]
		mut parent := unsafe { &BlockBox(entry.box) }
		children := typed_paint_child_nodes(entry.node, state)
		mut boxes := []BlockBox{cap: children.len}
		mut nodes := []&Node{cap: children.len}
		for child in children {
			box := block_box_from_typed_layout_shallow(child, state, parent.paint_transform)
			if box.tag_name == '' && !child.is_anonymous() && !child.is_generated_for_pseudo_element() { continue }
			boxes << box
			nodes << child
		}
		parent.children = boxes
		for child_index, child in nodes {
			queue << PaintArenaReferenceFrame{node: child, box: unsafe { &parent.children[child_index] }}
		}
		index++
	}
	return root
}

fn test_paint_arena_matches_separate_child_vectors_for_flow_special_and_generated_boxes() {
	for markup in [
		'<div style="transform:translate(3px,5px)">' + '<section><p>text <strong>bold</strong></p></section>'.repeat(64) + '</div>',
		'<style>p::before{content:"generated"}span{display:contents}</style><p><span>unboxed</span><br>end</p><input value="input"><svg width="20" height="20"><rect width="20" height="20" fill="red"/></svg>',
		'<div style="display:flex"><p>one</p><p>two</p></div><table style="border-collapse:collapse"><tr><td>A</td><td style="visibility:collapse">B</td></tr></table>',
	] {
		mut document := html.parse_document('<!doctype html>' + markup)
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 400, 300)
		result := document_layout_result(document)?
		root := result.root.first_child()?
		actual := build_typed_paint_tree_in_arena(root, result.state, [6]f64{})
		expected := paint_arena_reference_tree(root, result.state, [6]f64{})
		// Compare value snapshots and borrowed-owner identities without walking
		// the owners' document graphs or depending on vector headers.
		assert retained_paint_payload_equal(actual, expected)
		assert retained_paint_payload_equal(actual.paint_commands(), expected.paint_commands())
	}
}

fn test_paint_arena_child_slices_survive_collection_and_grow_without_overwriting_neighbors() {
	mut document := html.parse_document('<!doctype html><div id="first"><p>first child</p></div><div id="second"><p>second child</p></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	result := document_layout_result(document)?
	// Materialize the optional pointer before passing it by reference. Current
	// V otherwise passes the address of the optional's pointer payload as a Node.
	root := result.root.first_child()?
	mut tree := build_typed_paint_tree_in_arena(root, result.state, [6]f64{})
	mut body := &tree
	for index, child in tree.children {
		if child.tag_name == 'body' {
			body = unsafe { &tree.children[index] }
			break
		}
	}
	assert body.tag_name == 'body'
	assert body.children.len == 2
	neighbor := body.children[1]
	gc_collect()
	assert retained_paint_payload_equal(body.children[1], neighbor)
	mut first := &body.children[0]
	first.children << BlockBox{tag_name: 'added'}
	assert first.children.last().tag_name == 'added'
	assert retained_paint_payload_equal(body.children[1], neighbor)
	assert body.children[1].children[0].tag_name == 'p'
}

fn test_new_paint_arenas_preserve_previous_geometry_and_recordings_after_mutations() {
	mut document := html.parse_document('<!doctype html><div id="parent" style="width:300px"><p>text that wraps after the next layout</p></div>')
	defer { document.finalize() }
	previous := layout_document_typed_in_viewport(document, 400, 300)
	old_list := document.record_display_list()?
	retained_scene := retain_display_list_scene(old_list)
	defer { release_display_list_scene(retained_scene) }
	old_dump := old_list.dump()
	old_body := previous.children.filter(it.tag_name == 'body')[0]
	old_width := old_body.children[0].width
	mut parent := document.get_element_by_id('parent')?
	parent.set_attribute_value('style', 'width:80px')
	document.update_layout(.debugging)
	current := document_layout_result(document)?
	current_body := current.paint_tree.children.filter(it.tag_name == 'body')[0]
	assert current_body.children[0].width == 80
	assert old_body.children[0].width == old_width
	assert old_list.dump() == old_dump
	gc_collect()
	assert old_list.dump() == old_dump
}

fn test_paint_projection_retains_only_final_slots_after_traversal_workspace_expires() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut root := &Node{ document_: document, anonymous_: true, is_box_: true }
	for _ in 0 .. 64 {
		mut branch := &Node{ document_: document, anonymous_: true, is_box_: true }
		for _ in 0 .. 8 {
			branch.append_child(&Node{ document_: document, anonymous_: true, is_box_: true })
		}
		root.append_child(branch)
	}
	state := LayoutState.new()
	mut arena := platform.new_arena('paint traversal publication')
	entry := arena.enter()
	mut tree := build_typed_paint_tree_in_arena(root, state, [6]f64{})
	arena.leave(entry)
	used := arena.usage().used
	assert tree.children.len == 64
	for child in tree.children {
		assert child.children.len == 8
	}
	// Every child slice must still point into the published box arena after
	// the traversal has been freed (or poisoned), and growth must detach it.
	mut first := &tree.children[0]
	first.children << BlockBox{ tag_name: 'added' }
	assert first.children.len == 9
	assert tree.children[1].children.len == 8
	assert tree.children.last().children.len == 8
	$if prealloc {
		// Exactly 577 final records are required. The old BFS growth chain and
		// per-parent traversal vectors exceed the small publication allowance.
		limit := i64((577 + 2) * sizeof(BlockBox) + 4096)
		assert used < limit, '${used} bytes for 577 final paint slots'
	}
	arena.release()
}

fn test_paint_plan_flattens_wrappers_before_next_sibling_and_reuses_empty_stack() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut root := &Node{ document_: document, anonymous_: true, is_box_: true }
	mut first := &Node{ document_: document, anonymous_: true, is_box_: true }
	mut wrapper := &Node{ document_: document, is_inline_node_: true }
	mut nested := &Node{ document_: document }
	a := &Node{ document_: document, anonymous_: true, is_box_: true }
	b := &Node{ document_: document, anonymous_: true, is_box_: true }
	last := &Node{ document_: document, anonymous_: true, is_box_: true }
	leaf := &Node{ document_: document, anonymous_: true, is_box_: true }
	first.append_child(leaf)
	nested.append_child(a)
	wrapper.append_child(nested)
	wrapper.append_child(b)
	root.append_child(first)
	root.append_child(wrapper)
	root.append_child(last)
	plan := typed_paint_arena_plan(root, LayoutState.new())
	assert plan.len == 6
	assert plan[0].first_child == 1 && plan[0].child_count == 4
	assert plan[1].first_child == 5 && plan[1].child_count == 1
	for index, expected in [first, a, b, last, leaf] {
		assert voidptr(plan[index + 1].node) == voidptr(expected)
		assert plan[index + 1].parent == if index == 4 { 1 } else { 0 }
	}
}

fn test_paint_reference_compares_independently_allocated_svg_hit_data_by_value() {
	a := &SVGPathHitData{ has_fill: true }
	b := &SVGPathHitData{ has_fill: true }
	stroked := &SVGPathHitData{ has_fill: true, has_stroke: true }
	assert voidptr(a) != voidptr(b)
	assert retained_paint_payload_equal(a, b)
	assert !retained_paint_payload_equal(a, stroked)
}
