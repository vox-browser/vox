module layout

import html
import painting

fn test_html_svg_object_bounding_box_clip_uses_each_border_box_and_keeps_flex_layout() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}
		section{display:flex;position:absolute;left:10.5px;top:20px;width:120px}
		section>div{display:flex;height:40px;clip-path:url("#cut");background:navy}
		#first{width:36px;padding:1px;border:1px solid;box-sizing:content-box;height:36px}
		#second{flex:1}
		span{flex:1}
	</style><svg width="0" height="0"><defs>
		<clipPath id="cut" clipPathUnits="objectBoundingBox" transform="scale(0.005 0.005)">
			<rect width="200" height="200" rx="16"/>
		</clipPath>
	</defs></svg><section><div id="first"><span id="content"></span></div><div id="second"></div></section>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	root := layout_document_typed_in_viewport(document, 300, 150)
	for id in ['first', 'second'] {
		element := document.get_element_by_id(id) or { panic('element') }
		box := root.find_box(i64(element.as_node().unique_id())) or { panic('box') }
		clip := box.clips().clip_path or { panic('missing clip') }
		x := if id == 'first' { 10.5 } else { 50.5 }
		width := if id == 'first' { 40.0 } else { 80.0 }
		assert box.border_box() == LayoutRect{x, 20, width, 40}
		assert !clip.contains(painting.Point{x + 0.1, 20.1})
		assert clip.contains(painting.Point{x + width - 0.5, 40})
		assert !clip.contains(painting.Point{x + width + 0.5, 40})
		assert clip.segments.len > 4
	}
	content := document.get_element_by_id('content') or { panic('content') }
	assert content.get_bounding_client_rect().width == 36
	list := document.record_display_list() or { panic('display list') }
	assert display_list_commands(list).any(it.kind == 'fill_rect' && it.has_clip)
}

fn test_html_svg_clip_maps_child_transform_and_rejects_external_fragment_collisions() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}div{width:80px;height:40px}
		#a{clip-path:url(#shape)}#b{clip-path:url("https://example.invalid/file.svg#shape")}
	</style><svg width="0" height="0" style="position:absolute"><defs>
		<clipPath id="shape" clipPathUnits="objectBoundingBox">
			<rect width="50%" height="100%" transform="translate(.25 0)"/>
		</clipPath>
	</defs></svg><div id="a"></div><div id="b"></div>')
	defer { document.finalize() }
	root := layout_document_typed_in_viewport(document, 300, 150)
	a := document.get_element_by_id('a') or { panic('a') }
	box := root.find_box(i64(a.as_node().unique_id())) or { panic('box') }
	path := box.clips().clip_path or { panic('missing clip') }
	assert path.bounding_rect == painting.IntRect{20, 0, 40, 40}
	b := document.get_element_by_id('b') or { panic('b') }
	other := root.find_box(i64(b.as_node().unique_id())) or { panic('other') }
	assert other.clips().clip_path == none
}

fn test_html_svg_empty_clip_and_rebuilt_resource_are_distinct_from_missing_reference() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0}div{width:100px;height:50px;clip-path:url(#clip)}
	</style><svg style="position:absolute"><defs><clipPath id="clip" clipPathUnits="objectBoundingBox">
		<rect id="rect" width="0" height="1"/>
	</clipPath></defs></svg><div id="target"></div>')
	defer { document.finalize() }
	mut shape := document.get_element_by_id('rect') or { panic('rect') }
	target := document.get_element_by_id('target') or { panic('target') }
	for width in [0, 50, 100] {
		if width > 0 {
			shape.set_attribute_value('width', '${width}%')
			document.set_needs_full_style_update(true)
			document.set_needs_full_layout_tree_update(true)
		}
		root := layout_document_typed_in_viewport(document, 200, 100)
		box := root.find_box(i64(target.as_node().unique_id())) or { panic('target box') }
		clip := box.clips().clip_path or { panic('valid resource must keep its clip') }
		assert clip.bounding_rect.width == width
		assert clip.contains(painting.Point{25, 25}) == (width > 0)
		assert clip.contains(painting.Point{75, 25}) == (width == 100)
	}
}
