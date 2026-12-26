module layout

import dom
import html
import painting

fn test_sticky_snap_tracks_live_scroll_without_changing_retained_geometry() {
	mut document := html.parse_document('<!doctype html><style>
		body { margin:0 }
		#scroll { width:140px; height:80px; overflow:auto }
		#sticky { position:sticky; top:0.5px }
		#child { height:20px; overflow:hidden; background:rgb(10 20 30); font:14px/20px sans-serif }
	</style><div id="scroll"><div style="height:30px"></div><div id="sticky"><div style="height:1.75px"></div><div id="child">Sticky</div></div><div style="height:180px"></div></div>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 200, 150)
	scroll := document.get_element_by_id('scroll') or { panic('scroll') }
	mut scroller := scroll.paintable_box() or { panic('paintable') }
	mut result := document_layout_result(document) or { panic('layout') }
	mut initial_baseline := 0.0
	mut retained := 0
	for index, offset in [0, 40, 55, 0] {
		if index > 0 {
			assert scroller.set_scroll_offset(dom.CSSPixelPoint_{ y_: offset })
		}
		list := document.record_display_list() or { panic('display list') }
		commands := display_list_commands(list)
		text := commands.filter(it.kind == 'draw_text' && it.text == 'Sticky')
		assert text.len == 1
		baseline := text[0].glyph_translation_y + text[0].transform[5]
		if index == 0 {
			initial_baseline = baseline
			retained = result.paint_phase_command_count
		}
		assert result.paint_phase_command_count == retained
		expected := if offset == 0 { 32.0 } else { 2.0 }
		assert baseline == initial_baseline + expected - 32
		assert text[0].clip_y == expected
		assert text[0].clip_height == 20
		fills := commands.filter(it.kind == 'fill_rect' && it.height == 20)
		assert fills.len == 1
		assert fills[0].y + fills[0].transform[5] == expected
	}
}

fn test_sticky_clip_resnaps_independent_device_edges_and_keeps_svg_overrides() {
	context := CompatibilityFlattenedVisualContext{ sticky_y: -0.25, sticky_scale: 2 }
	clip := painting.ClipVisualData{
		rect: painting.IntRect{0, 20, 80, 40}
		device_pixel_scale: 2
		snap_top_residual: -0.25
		snap_bottom_residual: 0.25
	}
	assert sticky_clip_rect(clip, context) == LayoutRect{0, 9.75, 40, 20.5}
	override := painting.ClipVisualData{ ...clip, layout_rect_override: painting.Rect{1, 2, 3, 4} }
	assert sticky_clip_rect(override, context) == LayoutRect{1, 2, 3, 4}
	assert sticky_clip_rect(clip, CompatibilityFlattenedVisualContext{ sticky_y: 0.5 }) == LayoutRect{0, 10, 40, 20}
}

fn test_sticky_svg_viewport_snaps_once_before_nested_path_transforms() {
	mut document := html.parse_document('<!doctype html><style>
		body { margin:0 }
		#scroll { height:80px; overflow:auto }
		#sticky { position:sticky; top:.5px }
		svg { display:block; overflow:hidden; width:20px; height:20px }
	</style><div id="scroll"><div style="height:30px"></div><div id="sticky"><div style="height:1.75px"></div><svg><path transform="translate(0 .25)" d="M0 0H10V10Z"/></svg></div><div style="height:200px"></div></div>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout_document_typed_in_viewport(document, 200, 150)
	_ = document.record_display_list() or { panic('initial list') }
	scroll := document.get_element_by_id('scroll') or { panic('scroll') }
	mut scroller := scroll.paintable_box() or { panic('paintable') }
	assert scroller.set_scroll_offset(dom.CSSPixelPoint_{ y_: 40 })
	list := document.record_display_list() or { panic('display list') }
	paths := display_list_commands(list).filter(it.kind == 'draw_svg_path')
	assert paths.len == 1
	assert paths[0].clip_y == 2
	assert paths[0].svg().path_transform[5] + paths[0].transform[5] == 2.25
}
