module layout

import dom

// Measure the last included row in the actual grid. Fall back to full layout
// if it has no box, or if any deferred content could enter the viewport.
pub fn initial_rows_cover_viewport(document &dom.Document) bool {
	boundary := document.initial_row_boundary()
	if boundary == unsafe { nil } { return true }
	last := boundary.previous_element_sibling() or { return false }
	bridge := last.as_node().layout_node() or { return false }
	if bridge.layout_handle == unsafe { nil } { return false }
	node := unsafe { &Node(bridge.layout_handle) }
	styled := node.as_node_with_style() or { return false }
	result := document_layout_result(document) or { return false }
	used := result.used_values_for(styled) or { return false }
	viewport := document.layout_viewport_rect()
	return used.cumulative_offset().y().to_double() >= viewport.y + 2 * viewport.height
}
