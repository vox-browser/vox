module layout

import css
import dom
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

fn test_layout_input_signatures_refresh_video_metadata_with_distinct_seeds() {
	document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'video')!
	mut model := html.html_video_element_model_for_dom_element(unsafe { &dom.HTMLVideoElement(element) })
	mut media := model.media
	media.set_ready_state(.have_metadata)
	box := VideoBox.new(document, element, css.ComputedProperties.new())
	node := unsafe { &Node(box) }
	mut sizes := map[u32]ReplacedSizeEntry{}
	mut geometries := map[u64]SizeQueryContainerGeometry{}
	mut previous := u64(0)
	for width in [u32(640), 800, 640] {
		model.set_video_dimensions(width, 360)
		seed := u64(12345)
		combined := reset_images_and_sign_replaced_sizes_by_node(node, seed, mut sizes, mut geometries)
		assert combined == mix_replaced_natural_size(seed, node)
		assert combined != previous
		previous = combined
		assert sizes.len == 1
		entry := sizes[box.layout_index()] or { panic('missing video') }
		assert entry.hash == replaced_size_hash(node)
		assert entry.hash != combined
	}
}
