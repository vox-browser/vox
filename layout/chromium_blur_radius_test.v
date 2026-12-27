module layout

import dom
import html
import math

fn test_fractional_blur_radii_reach_paint_before_device_scaling() {
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		mut document := html.parse_document('<!doctype html><div id="target" style="width:64px;height:52px;
			filter:blur(4.01px) brightness(.6);backdrop-filter:blur(4.001px)"></div>')
		defer { document.finalize() }
		document.set_font_rendering_policy(policy)
		root := layout_document_typed_in_viewport(document, 200, 150)
		element := document.get_element_by_id('target') or { panic('missing target') }
		box := root.find_box(i64(element.as_node().unique_id())) or { panic('missing box') }
		filter := box.filters().filter.to_gfx_filter(2) or { panic('missing filter') }
		backdrop := box.filters().backdrop_filter.to_gfx_filter(2) or { panic('missing backdrop') }
		assert filter.operations.len == 2
		assert filter.operations[1].kind == 'blur'
		assert backdrop.operations.len == 1
		assert backdrop.operations[0].kind == 'blur'
		expected := if policy == .chromium { 4.01 } else { 4.015625 }
		expected_backdrop := if policy == .chromium { 4.001 } else { 4.0 }
		assert math.abs(filter.operations[1].first - 2 * expected) < 1e-6
		assert math.abs(backdrop.operations[0].first - 2 * expected_backdrop) < 1e-6
	}
}

fn test_chromium_drop_shadow_preserves_lengths_across_layout_grid_boundaries() {
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		mut document := html.parse_document('<!doctype html><div id="target" style="width:64px;height:52px;
			filter:drop-shadow(2.999px -2.001px 4.01px black)"></div>')
		defer { document.finalize() }
		document.set_font_rendering_policy(policy)
		root := layout_document_typed_in_viewport(document, 200, 150)
		element := document.get_element_by_id('target') or { panic('missing target') }
		box := root.find_box(i64(element.as_node().unique_id())) or { panic('missing box') }
		filter := box.filters().filter.to_gfx_filter(2) or { panic('missing shadow') }
		assert filter.operations.len == 1
		op := filter.operations[0]
		assert op.kind == 'drop-shadow'
		if policy == .chromium {
			assert math.abs(op.first - 5.998) < 1e-6
			assert math.abs(op.second + 4.002) < 1e-6
			assert math.abs(op.third - 8.02) < 1e-6
		} else {
			assert op.first == 6
			assert op.second == -4
			assert op.third == 8.03125
		}
	}
}
