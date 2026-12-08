module layout

import dom
import html
import os

fn test_initial_resource_style_preparation_preserves_scroll_and_later_geometry() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}#target{width:50vw;height:20px;background:url(https://background.test/shape.svg)}</style><div id="target"></div>')
	defer { document.finalize() }
	document.set_viewport_rect(dom.Rect{7, 11, 100, 100})
	prepare_initial_resource_styles(document, 320, 200)
	viewport := document.viewport_rect()
	assert viewport.x == 7 && viewport.y == 11
	assert viewport.width == 320 && viewport.height == 200
	assert document.layout_root == unsafe { nil }
	_ = layout_document_typed_in_viewport(document, 320, 200)
	target := document.get_element_by_id('target')?
	result := document_layout_result(document)?
	box := result.paint_tree.find_box(i64(target.as_node().unique_id()))?
	assert box.width == 160 && box.height == 20
}

fn test_initial_layout_uses_current_styles_and_keeps_later_invalidation() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}.hidden{display:none}</style><section id="parent"></section>')
	defer { document.finalize() }
	document.set_needs_full_layout_tree_update(true)
	parent := document.get_element_by_id('parent')?
	mut parent_node := parent.as_node()
	parent_node.set_needs_layout_tree_update(false, .style_change)
	mut target := document.create_element('div')!
	target.set_attribute_value('style', 'width:90px;height:20px')
	parent_node.append_child(target.as_node())!
	control := os.getenv('VOX_RETAIN_INITIAL_LAYOUT_INVALIDATIONS') == '1'
	assert parent_node.needs_layout_tree_update_() == control
	prepare_initial_resource_styles(document, 320, 200)
	assert parent_node.needs_layout_tree_update_() == control
	assert document.layout_engine_handle() == unsafe { nil }
	_ = layout_document_typed_in_viewport(document, 320, 200)
	assert document.layout_is_up_to_date()
	result := document_layout_result(document)?
	box := result.paint_tree.find_box(i64(target.as_node().unique_id()))?
	assert box.width == 90 && box.height == 20

	target.set_attribute_value('class', 'hidden')
	document.update_style()
	assert parent_node.needs_layout_tree_update_()
	_ = layout_document_typed_in_viewport(document, 320, 200)
	assert target.unsafe_layout_node() == none

	added := document.create_element('p')!
	parent_node.append_child(added.as_node())!
	assert parent_node.needs_layout_tree_update_()
	_ = layout_document_typed_in_viewport(document, 320, 200)
	assert added.unsafe_layout_node() != none
}
