module layout

import css
import dom
import html

fn test_active_containment_blocks_body_canvas_color_in_both_read_and_paint_paths() {
	for owner in ['html', 'body'] {
		for containment in ['contain:size', 'contain:inline-size', 'contain:layout',
			'contain:paint', 'contain:style', 'contain:content', 'contain:strict',
			'container-type:size', 'container-type:inline-size', 'content-visibility:hidden'] {
			mut document := html.parse_document('<!doctype html><style>html{background:transparent}body{margin:20px;width:100px;height:40px;background:rgb(12 34 56)}${owner}{${containment}}</style><body id="body"></body>')
			defer { document.finalize() }
			root := layout_document_typed_in_viewport(document, 320, 200)
			body := document.get_element_by_id('body') or { panic('missing body') }
			assert document.background_color().a == 0, '${owner} ${containment}'
			assert root.background_color.a == 0, '${owner} ${containment}'
			if body_box := root.find_box(i64(body.as_node().unique_id())) {
				assert !body_box.skip_background_paint, '${owner} ${containment}'
			} else {
				// A hidden html element keeps its own box and omits its descendants.
				assert owner == 'html' && containment == 'content-visibility:hidden'
			}
		}
	}
}

fn test_inline_body_ignores_size_layout_and_paint_containment_for_canvas_propagation() {
	for containment in ['contain:size', 'contain:inline-size', 'contain:layout',
		'contain:paint', 'container-type:scroll-state', 'contain:none', 'content-visibility:auto'] {
		mut document := html.parse_document('<!doctype html><style>html{background:transparent}body{display:inline;${containment};background:rgb(12 34 56)}</style><body>text</body>')
		defer { document.finalize() }
		root := layout_document_typed_in_viewport(document, 320, 200)
		assert document.background_color() == dom.Color{12, 34, 56, 255}, containment
		assert root.background_color == css.Color{12, 34, 56, 255}, containment
	}
}

fn test_inline_body_style_containment_still_blocks_canvas_propagation() {
	for containment in ['contain:style', 'content-visibility:hidden'] {
		mut document := html.parse_document('<!doctype html><style>html{background:transparent}body{display:inline;${containment};background:rgb(12 34 56)}</style><body>text</body>')
		defer { document.finalize() }
		root := layout_document_typed_in_viewport(document, 320, 200)
		assert document.background_color().a == 0, containment
		assert root.background_color.a == 0, containment
	}
}

fn test_content_visibility_auto_keeps_body_canvas_propagation() {
	for owner in ['html', 'body'] {
		mut document := html.parse_document('<!doctype html><style>html{background:transparent}body{background:rgb(12 34 56)}${owner}{content-visibility:auto}</style><body></body>')
		defer { document.finalize() }
		root := layout_document_typed_in_viewport(document, 320, 200)
		assert document.background_color() == dom.Color{12, 34, 56, 255}, owner
		assert root.background_color == css.Color{12, 34, 56, 255}, owner
	}
}

fn test_root_background_color_remains_canvas_color_under_containment() {
	mut document := html.parse_document('<!doctype html><style>html{contain:paint;background:rgb(70 80 90)}body{background:rgb(12 34 56)}</style><body></body>')
	defer { document.finalize() }
	root := layout_document_typed_in_viewport(document, 320, 200)
	assert document.background_color() == dom.Color{70, 80, 90, 255}
	assert root.background_color == css.Color{70, 80, 90, 255}
}
