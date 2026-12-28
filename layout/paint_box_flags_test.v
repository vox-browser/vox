module layout

import html

fn test_projected_box_flags_match_layout_node_classification() {
	for chromium in [false, true] {
		mut document := html.parse_document('<!doctype html>
			<div id="sticky" style="position:sticky;top:0">sticky</div>
			<div id="fixed" style="position:fixed">fixed</div>
			<div id="abs" style="position:absolute">absolute</div>
			<div id="float" style="float:left">float</div>
			<span id="block" style="display:inline-block">block</span>
			<table id="table" style="display:inline-table"><tr><td>cell</td></tr></table>
			<div style="display:flex"><div id="flex" style="float:left;z-index:2">item</div></div>
			<div style="display:grid"><div id="grid">item</div></div>')
		defer { document.finalize() }
		if chromium { document.set_font_rendering_policy(.chromium) }
		_ = layout_document_typed_in_viewport(document, 320, 240)
		state := document_layout_result(document)?.state
		for id in ['sticky', 'fixed', 'abs', 'float', 'block', 'table', 'flex', 'grid'] {
			element := document.get_element_by_id(id)?
			node := unsafe { &Node(element.as_node().unsafe_layout_node()?.real_layout_handle()) }
			box := uncached_block_box_from_typed_layout_shallow(node, state, [6]f64{})
			assert box.positioned == (node.is_positioned() || id == 'flex')
			assert box.sticky_position == node.is_sticky_position()
			assert box.absolutely_positioned == node.is_absolutely_positioned()
			assert box.floating == node.is_floating()
			assert box.inline_or_replaced == (node.is_inline() || node.is_replaced_box())
			assert box.inline_painting_context == (node.is_inline_block() || node.is_inline_table())
			assert box.atomic_in_flow == (node.is_flex_item() || node.is_grid_item()
				|| (document.font_rendering_policy() == .chromium && node.is_inline() && node.is_atomic_inline()))
		}
	}
}
