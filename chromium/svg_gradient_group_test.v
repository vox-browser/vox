module main

import html
import layout
import painting

fn svg_gradient_group_test_command() layout.PaintCommand {
	return layout.PaintCommand{
		kind:     'draw_svg_path'
		svg_data: &layout.PaintSVGPathData{
			path_data:         [f32(0), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
			svg_gradient_data: &layout.PaintSVGGradientData{
				fill_linear_gradient: painting.SVGLinearGradientPaintStyle{
					gradient: painting.SVGGradientPaintStyle{
						color_stops: [painting.ColorStop{ color: painting.Color{255, 0, 0, 255} }]
					}
				}
			}
		}
	}
}

fn test_gradient_fill_group_stops_at_layer_clip_or_effect_changes() {
	base := svg_gradient_group_test_command()
	assert chromium_svg_gradient_run_end([base, base, base], [0, 0, 1], 0) == 2
	assert chromium_svg_gradient_run_end([base, base], [0, 1], 0) == 0
	assert chromium_svg_gradient_run_end([base], [0], 0) == 0
	assert chromium_svg_gradient_run_end([base, base], [], 0) == 0
	for barrier in [
		layout.PaintCommand{ kind: 'begin_css_effect_layer' },
		layout.PaintCommand{ ...base, opacity: 0.5 },
		layout.PaintCommand{ ...base, group_opacity: 0.5 },
		layout.PaintCommand{ ...base, stroke_color: '#000', stroke_width: 1 },
		layout.PaintCommand{ ...base, has_clip: true, clip_width: 10, clip_height: 10 },
	] {
		assert chromium_svg_gradient_run_end([base, base, barrier, base], [0, 0, 0, 0], 0) == 2
	}
}

fn test_gradient_fill_group_accepts_shared_rectangular_clips_and_rejects_rounded_clips() {
	base := svg_gradient_group_test_command()
	clipped := layout.PaintCommand{
		...base
		has_clip:    true
		clip_width:  20
		clip_height: 20
		clip_list:   &layout.PaintClipList{ items: [layout.PaintClip{}] }
	}
	assert chromium_svg_gradient_run_end([clipped, clipped], [1, 1], 0) == 2
	rounded := layout.PaintCommand{
		...clipped
		clip_list: &layout.PaintClipList{
			items: [layout.PaintClip{
				corner_radii: layout.BoxRadii{ top_left: layout.CornerRadius{ x: 2, y: 2 } }
			}]
		}
	}
	assert chromium_svg_gradient_run_end([rounded, rounded], [1, 1], 0) == 0
}

fn test_gradient_fill_group_duplicates_single_stop_and_preserves_stop_alpha() {
	assert chromium_svg_gradient_stops(painting.SVGGradientPaintStyle{}).len == 0
	data := chromium_svg_gradient_stops(painting.SVGGradientPaintStyle{
		color_stops: [painting.ColorStop{ color: painting.Color{255, 128, 0, 128}, position: 0.7 }]
	})
	assert data.len == 10
	assert data[0] == 1 && data[1] == f32(128) / 255 && data[2] == 0
	assert data[3] == f32(128) / 255 && data[4] == 0
	assert data[5] == data[0] && data[8] == data[3] && data[9] == 1
}

fn test_mixed_svg_fills_keep_one_multisample_pass_in_paint_order() {
	gradient := svg_gradient_group_test_command()
	solid := layout.PaintCommand{
		kind: 'draw_svg_path'
		color: '#fff'
		svg_data: &layout.PaintSVGPathData{
			path_data: gradient.svg_data.path_data
			fill_opacity: 0.75
		}
	}
	for pair in [[solid, gradient], [gradient, solid]] {
		assert chromium_svg_gradient_run_end(pair, [2, 2], 0) == 2
		assert chromium_svg_gradient_run_end(pair, [2, 3], 0) == 0
	}
	assert chromium_svg_gradient_run_end([solid, solid, gradient, solid, gradient],
		[1, 1, 1, 1, 1], 0) == 5
	// Pure solid runs keep their own stroke and opacity handling.
	assert chromium_svg_gradient_run_end([solid, solid], [2, 2], 0) == 0
	for barrier in [
		layout.PaintCommand{ ...solid, stroke_color: '#eee', stroke_width: 1 },
		layout.PaintCommand{ ...solid, color: '' },
		layout.PaintCommand{ ...solid, opacity: 0.75 },
		layout.PaintCommand{ ...solid, group_opacity: 0.75 },
		layout.PaintCommand{ ...solid, has_clip: true, clip_width: 20, clip_height: 20 },
		layout.PaintCommand{ kind: 'begin_css_filter_layer' },
	] {
		assert chromium_svg_gradient_run_end([gradient, barrier, solid], [2, 2, 2], 0) == 0
		assert chromium_svg_gradient_run_end([solid, gradient, barrier], [2, 2, 2], 0) == 2
	}
}

fn test_svg_gradient_batch_keeps_stop_storage_across_multiple_descriptors() {
	gradient := svg_gradient_group_test_command()
	mut buffers := [][]f32{}
	first := chromium_svg_gradient_path(&gradient, mut buffers) or { panic('missing gradient') }
	assert first.gradient == 1 && first.stop_count == 2
	for _ in 0 .. 16 {
		_ = chromium_svg_gradient_path(&gradient, mut buffers) or { panic('missing gradient') }
	}
	assert buffers.len == 17
	assert voidptr(first.stops) == buffers[0].data
	assert buffers[0][0] == 1 && buffers[0][1] == 0 && buffers[0][9] == 1
}

fn test_svg_opacity_batches_keep_shared_coverage_and_apply_alpha_once() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}</style>
		<svg width="18.75" height="18.75" viewBox="0 0 20 20">
		<linearGradient id="g"><stop stop-color="gold"/><stop offset="1" stop-color="orange"/></linearGradient>
		<path fill="black" d="M2 10L10 2L18 10L10 18Z"/>
		<g opacity=".6"><path fill="url(#g)" fill-opacity=".5" d="M2 10L10 2L18 10L10 18Z"/></g>
		<g opacity=".6"><path fill="black" d="M2 10L10 2L18 10L10 18Z"/>
		<path fill="url(#g)" d="M2 10L10 2L18 10L10 18Z"/></g></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut groups := 0
	for i, command in commands {
		if command.kind != 'begin_css_effect_layer' { continue }
		groups++
		if groups == 1 {
			assert plan.command_layers[i - 1] == plan.command_layers[i]
			assert command.visual_layer().svg_graphics_opacity
			assert chromium_svg_batch_fill_supported(&commands[i - 1], 1)
			assert chromium_svg_batch_fill_supported(&commands[i + 1], command.visual_layer().opacity)
			assert chromium_svg_same_fill_clip(&commands[i - 1], &commands[i + 1])
			assert chromium_svg_opacity_clip_contains_fill(&commands[i], &commands[i + 1])
			pair := chromium_svg_opacity_pair(commands, plan.command_layers, i - 1) or {
				panic('expected a shared fill batch')
			}
			assert pair.len == 2
			assert pair[0].svg_data.fill_opacity == 1
			assert f32(pair[1].svg_data.fill_opacity) == f32(0.3)
			assert pair[1].opacity == 1 && pair[1].group_opacity == 1
			assert commands[i + 1].svg_data.fill_opacity == 0.5
		} else {
			assert chromium_svg_gradient_run_end(commands, plan.command_layers, i + 1) == i + 3
			assert commands[i + 2].svg_data.fill_opacity == 1
		}
	}
	assert groups == 2
}

fn test_svg_opacity_batch_requires_balanced_graphics_scope_and_matching_clips() {
	layer := &layout.PaintVisualLayer{
		kind: .css_effect
		scope_id: 7
		opacity: 0.5
		svg_graphics_opacity: true
	}
	opening := layout.PaintCommand{ kind: 'begin_css_effect_layer', visual_layer_data: layer }
	closing := layout.PaintCommand{ kind: 'end_css_effect_layer', visual_layer_data: layer }
	base := svg_gradient_group_test_command()
	inner := layout.PaintCommand{ ...base, opacity: 0.5, group_opacity: 0.5 }
	layers := [1, 1, 1, 1]
	folded := chromium_svg_folded_fill([opening, inner, closing], [1, 1, 1], 0) or {
		panic('expected a single SVG fill')
	}
	assert folded.svg_data.fill_opacity == 0.5
	assert chromium_svg_folded_fill([opening, inner, inner, closing], layers, 0) == none
	assert chromium_svg_opacity_pair([base, opening, inner, closing], layers, 0) != none
	assert chromium_svg_opacity_pair([base, opening, inner, closing], [0, 1, 1, 1], 0) == none
	assert chromium_svg_gradient_run_end([opening, inner, inner, closing], layers, 1) == 3
	assert chromium_svg_gradient_run_end([opening, inner, inner, closing], [1, 1, 1, 2], 1) == 1
	assert chromium_svg_gradient_run_end([inner, inner], [1, 1], 0) == 0
	for changed in [
		layout.PaintVisualLayer{ ...*layer, scope_id: 8 },
		layout.PaintVisualLayer{ ...*layer, svg_graphics_opacity: false },
		layout.PaintVisualLayer{ ...*layer, blend_mode: .multiply },
		layout.PaintVisualLayer{ ...*layer, opacity: 0.25 },
	] {
		other := layout.PaintCommand{ ...opening, visual_layer_data: &changed }
		assert chromium_svg_opacity_pair([base, other, inner, closing], layers, 0) == none
		assert chromium_svg_gradient_run_end([other, inner, inner, closing], layers, 1) == 1
	}
	clipped := layout.PaintCommand{ ...opening, has_clip: true, clip_width: 8, clip_height: 8 }
	assert chromium_svg_opacity_pair([base, clipped, inner, closing], layers, 0) == none
	first := layout.PaintCommand{
		...base
		has_clip: true
		clip_width: 20
		clip_height: 20
		clip_list: &layout.PaintClipList{ items: [layout.PaintClip{}] }
	}
	second := layout.PaintCommand{
		...inner
		has_clip: true
		clip_width: 20
		clip_height: 20
		clip_list: &layout.PaintClipList{ items: [layout.PaintClip{}] }
	}
	assert chromium_svg_opacity_pair([first, opening, second, closing], layers, 0) != none
	narrow := layout.PaintCommand{ ...second, clip_width: 10 }
	assert chromium_svg_opacity_pair([first, opening, narrow, closing], layers, 0) == none
	translucent := layout.PaintCommand{
		...base
		svg_data: &layout.PaintSVGPathData{ ...base.svg_data, fill_opacity: 0.5 }
	}
	assert chromium_svg_gradient_run_end([translucent], [0], 0) == 1
}
