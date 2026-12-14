module layout

import html

fn test_layout_input_snapshot_preserves_previous_container_sizes_and_replaced_boxes() {
	mut document := html.parse_document('<!doctype html><div id="host" style="width:180px;height:90px"><img id="photo" style="width:60px;height:30px"><span>text</span></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	result := document_layout_result(document) or { panic('layout') }
	mut host := document.get_element_by_id('host') or { panic('host') }
	mut photo := document.get_element_by_id('photo') or { panic('photo') }
	host.set_is_size_query_container()
	photo.set_is_size_query_container()
	mut sizes := map[u32]ReplacedSizeEntry{}
	mut previous := map[u64]SizeQueryContainerGeometry{}
	signature := snapshot_layout_inputs(result.root, mut sizes, mut previous)
	assert signature == result.state.committed_pass_.replaced_signature
	assert sizes.len == 1
	assert previous.len == 2
	_ = prepare_dom_layout_attachment(result.root)
	outer := previous[u64(voidptr(host))] or { panic('outer') }
	inner := previous[u64(voidptr(photo))] or { panic('inner') }
	assert outer.has_geometry && outer.width == 180 && outer.height == 90
	assert inner.has_geometry && inner.width == 60 && inner.height == 30
	mut pending := map[u64]SizeQueryContainerGeometry{}
	_ = snapshot_layout_inputs(result.root, mut sizes, mut pending)
	assert pending.len == 2
	pending_photo := pending[u64(voidptr(photo))] or { panic('pending image') }
	assert !pending_photo.has_geometry
}
