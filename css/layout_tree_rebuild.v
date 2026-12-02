module css

import dom

fn mark_layout_tree_rebuild_for_style_change(node &dom.Node, reason dom.SetNeedsLayoutTreeUpdateReason) {
	// A display:contents change normally rebuilds the parent's box subtree.
	// Top-layer boxes instead belong to the dedicated top-layer pass, which
	// checks the element's own dirty flag even when it currently has no box.
	if element := node.as_element() {
		if element.rendered_in_top_layer() {
			mut target := unsafe { &dom.Node(node) }
			target.set_needs_layout_tree_update(true, reason)
			return
		}
	}
	if parent := node.parent_or_shadow_host_element() {
		mut target := unsafe { &dom.Node(parent.as_node()) }
		target.set_needs_layout_tree_update(true, reason)
	} else {
		mut target := unsafe { &dom.Node(node) }
		target.set_needs_layout_tree_update(true, reason)
	}
}
