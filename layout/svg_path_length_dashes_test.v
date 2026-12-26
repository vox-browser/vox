module layout

import html

fn test_svg_author_path_length_matches_paint_and_dom_stroke_hit_geometry() {
	for author_length in ['100', '0', '-5', 'invalid', ''] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}</style>
			<svg width="240" height="100"><path id="path" d="M0 20H200" pathLength="${author_length}"
				fill="none" stroke="black" stroke-width="4" stroke-dasharray="25 100" stroke-dashoffset="5"/></svg>')
		defer { document.finalize() }
		root := layout_document_typed_in_viewport(document, 300, 150)
		paths := root.paint_commands().filter(it.kind == 'draw_svg_path')
		assert paths.len == 1
		element := document.get_element_by_id('path') or { panic('missing path') }
		geometry := svg_dom_geometry(element)
		expected := if author_length == '0' { []f64{} } else if author_length == '100' { [f64(50), 200] } else { [f64(25), 100] }
		expected_offset := if author_length == '0' { 0.0 } else if author_length == '100' { 10.0 } else { 5.0 }
		assert paths[0].svg().stroke_dasharray == expected
		assert paths[0].svg().stroke_dashoffset == expected_offset
		assert geometry.dashes == expected.map(f32(it))
		assert geometry.dash_offset == expected_offset
		assert geometry.contains_point(30, 20, true) == (author_length in ['100', '0'])
		assert geometry.contains_point(80, 20, true) == (author_length == '0')
		assert geometry.path.length() == 200
	}
}

fn test_svg_path_length_mutation_invalidates_layout_and_refreshes_retained_strokes() {
	mut document := html.parse_document('<!doctype html><svg width="240" height="100"><path id="path"
		d="M10 20H110" fill="none" stroke="black" stroke-dasharray="2 3"/></svg>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 300, 150)
	mut element := document.get_element_by_id('path') or { panic('missing path') }
	mut layout_node := element.as_node().layout_node() or { panic('missing layout node') }
	layout_node.reset_needs_layout_update()
	element.set_attribute_value('pathLength', '10')
	assert layout_node.needs_layout_update()
	document.update_layout(.debugging)
	paths := display_list_commands(document.record_display_list() or { panic('missing paint') })
		.filter(it.kind == 'draw_svg_path')
	assert paths.len == 1
	assert paths[0].svg().stroke_dasharray == [f64(20), 30]
	assert svg_dom_geometry(element).dashes == [f32(20), 30]
}

fn test_chromium_svg_dashes_retain_fractional_user_units_before_path_length_scaling() {
	mut document := html.parse_document('<!doctype html><svg width="120" height="120" viewBox="0 0 20 20">
		<path id="path" d="M0 10H20" fill="none" stroke="black" pathLength="10"
			stroke-dasharray="1.2px .7 2.1" stroke-dashoffset="-.3px"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	root := layout_document_typed_in_viewport(document, 300, 150)
	paths := root.paint_commands().filter(it.kind == 'draw_svg_path')
	assert paths.len == 1
	shape := svg_dom_geometry(document.get_element_by_id('path') or { panic('missing path') })
	expected := [f32(2.4), 1.4, 4.2, 2.4, 1.4, 4.2]
	assert paths[0].svg().stroke_dasharray.map(f32(it)) == expected
	assert shape.dashes == expected
	assert f32(paths[0].svg().stroke_dashoffset) == f32(-0.6)
	assert shape.dash_offset == paths[0].svg().stroke_dashoffset
}

fn test_chromium_percentage_strokes_use_the_normalized_viewbox_diagonal() {
	mut document := html.parse_document('<!doctype html><svg width="140" height="100" viewBox="0 0 14 2">
		<path id="path" d="M0 1H14" fill="none" stroke="black" stroke-width="5%"
			stroke-dasharray="12% 7%" stroke-dashoffset="3%"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	root := layout_document_typed_in_viewport(document, 300, 150)
	paths := root.paint_commands().filter(it.kind == 'draw_svg_path')
	assert paths.len == 1
	shape := svg_dom_geometry(document.get_element_by_id('path') or { panic('missing path') })
	// The normalized diagonal of a 14 by 2 viewBox is 10 user units.
	assert paths[0].stroke_width == 0.5 && shape.stroke_width == 0.5
	assert paths[0].svg().stroke_dasharray.map(f32(it)) == [f32(1.2), 0.7]
	assert shape.dashes == [f32(1.2), 0.7]
	assert f32(paths[0].svg().stroke_dashoffset) == f32(0.3)
	assert shape.dash_offset == paths[0].svg().stroke_dashoffset
}

fn test_chromium_svg_mask_preserves_fractional_stroke_geometry() {
	mut document := html.parse_document('<!doctype html><svg width="40" height="40" viewBox="0 0 20 20">
		<defs><mask id="pattern"><path d="M0 10H20" fill="none" stroke="white"
			stroke-width="1.2" stroke-dasharray="2.3 .7" stroke-dashoffset="-.1"/></mask></defs>
		<rect width="20" height="20" fill="red" mask="url(#pattern)"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 300, 150)
	masks := display_list_commands(document.record_display_list() or { panic('missing paint') })
		.filter(it.kind == 'begin_svg_mask_layer')
	assert masks.len == 1
	operations := masks[0].mask_clip().mask_operations
	assert operations.len == 1
	assert f32(operations[0].stroke_width) == f32(1.2)
	assert operations[0].stroke_dasharray == [f32(2.3), 0.7]
	assert operations[0].stroke_dashoffset == f32(-0.1)
}
