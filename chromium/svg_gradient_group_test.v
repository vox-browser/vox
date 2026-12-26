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
	assert chromium_svg_fill_run_end([base, base, base], [0, 0, 1], 0) == 2
	assert chromium_svg_fill_run_end([base, base], [0, 1], 0) == 1
	assert chromium_svg_fill_run_end([base], [0], 0) == 1
	assert chromium_svg_fill_run_end([base, base], [], 0) == 0
	for barrier in [
		layout.PaintCommand{ kind: 'begin_css_effect_layer' },
		layout.PaintCommand{ ...base, opacity: 0.5 },
		layout.PaintCommand{ ...base, group_opacity: 0.5 },
		layout.PaintCommand{ ...base, stroke_color: '#000', stroke_width: 0 },
		layout.PaintCommand{ ...base, has_clip: true, clip_width: 10, clip_height: 10 },
	] {
		assert chromium_svg_fill_run_end([base, base, barrier, base], [0, 0, 0, 0], 0) == 2
	}
}

fn test_gradient_fill_group_accepts_shared_rectangular_clips_and_rejects_empty_rounded_clips() {
	base := svg_gradient_group_test_command()
	clipped := layout.PaintCommand{
		...base
		has_clip:    true
		clip_width:  20
		clip_height: 20
		clip_list:   &layout.PaintClipList{ items: [layout.PaintClip{}] }
	}
	assert chromium_svg_fill_run_end([clipped, clipped], [1, 1], 0) == 2
	rounded := layout.PaintCommand{
		...clipped
		clip_list: &layout.PaintClipList{
			items: [layout.PaintClip{
				corner_radii: layout.BoxRadii{ top_left: layout.CornerRadius{ x: 2, y: 2 } }
			}]
		}
	}
	assert chromium_svg_fill_run_end([rounded, rounded], [1, 1], 0) == 0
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
		assert chromium_svg_fill_run_end(pair, [2, 2], 0) == 2
		assert chromium_svg_fill_run_end(pair, [2, 3], 0) == int(pair[0].svg_data.has_gradient_fill())
	}
	assert chromium_svg_fill_run_end([solid, solid, gradient, solid, gradient],
		[1, 1, 1, 1, 1], 0) == 5
	// Pure solid runs keep their own stroke and opacity handling.
	assert chromium_svg_fill_run_end([solid, solid], [2, 2], 0) == 0
	for barrier in [
		layout.PaintCommand{ ...solid, stroke_color: '#eee', stroke_width: 0 },
		layout.PaintCommand{ ...solid, color: '' },
		layout.PaintCommand{ ...solid, opacity: 0.75 },
		layout.PaintCommand{ ...solid, group_opacity: 0.75 },
		layout.PaintCommand{ ...solid, has_clip: true, clip_width: 20, clip_height: 20 },
		layout.PaintCommand{ kind: 'begin_css_filter_layer' },
	] {
		assert chromium_svg_fill_run_end([gradient, barrier, solid], [2, 2, 2], 0) == 1
		assert chromium_svg_fill_run_end([solid, gradient, barrier], [2, 2, 2], 0) == 2
	}
}

fn test_svg_gradient_batch_keeps_stop_storage_across_multiple_descriptors() {
	gradient := svg_gradient_group_test_command()
	mut buffers := [][]f32{}
	first := chromium_svg_gradient_path(&gradient, false, 1, mut buffers) or { panic('missing gradient') }
	assert first.gradient == 1 && first.stop_count == 2
	for _ in 0 .. 16 {
		_ = chromium_svg_gradient_path(&gradient, false, 1, mut buffers) or { panic('missing gradient') }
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
			assert chromium_svg_batch_paint_supported(&commands[i - 1], 1)
			assert chromium_svg_batch_paint_supported(&commands[i + 1], command.visual_layer().opacity)
			assert chromium_svg_same_fill_clip(&commands[i - 1], &commands[i + 1])
			assert chromium_svg_opacity_clip_contains_fill(&commands[i], &commands[i + 1])
			assert chromium_svg_fill_run_end(commands, plan.command_layers, i - 1) == i + 3
			assert chromium_svg_fill_run_end(commands, plan.command_layers, i) == i + 3
			assert chromium_svg_run_surface(commands, i) == .inline_path
			mut buffers := [][]f32{}
			paint := chromium_svg_gradient_path(&commands[i + 1], false, commands[i + 1].group_opacity,
				mut buffers) or { panic('missing gradient') }
			assert paint.opacity == f32(0.3)
			assert commands[i + 1].svg_data.fill_opacity == 0.5
		} else {
			assert chromium_svg_fill_run_end(commands, plan.command_layers, i + 1) == i + 3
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
	assert chromium_svg_foldable_fill([opening, inner, closing], [1, 1, 1], 0, 1)
	assert !chromium_svg_foldable_fill([opening, inner, inner, closing], layers, 0, 1)
	assert chromium_svg_fill_run_end([base, opening, inner, closing], layers, 0) == 4
	assert chromium_svg_fill_run_end([base, opening, inner, closing], [0, 1, 1, 1], 0) == 1
	assert chromium_svg_fill_run_end([opening, inner, inner, closing], layers, 1) == 3
	assert chromium_svg_fill_run_end([opening, inner, inner, closing], [1, 1, 1, 2], 1) == 1
	assert chromium_svg_fill_run_end([inner, inner], [1, 1], 0) == 0
	for changed in [
		layout.PaintVisualLayer{ ...*layer, scope_id: 8 },
		layout.PaintVisualLayer{ ...*layer, svg_graphics_opacity: false },
		layout.PaintVisualLayer{ ...*layer, blend_mode: .multiply },
		layout.PaintVisualLayer{ ...*layer, opacity: 0.25 },
	] {
		other := layout.PaintCommand{ ...opening, visual_layer_data: &changed }
		assert chromium_svg_fill_run_end([base, other, inner, closing], layers, 0) == 1
		assert chromium_svg_fill_run_end([other, inner, inner, closing], layers, 1) == 1
	}
	clipped := layout.PaintCommand{ ...opening, has_clip: true, clip_width: 8, clip_height: 8 }
	assert chromium_svg_fill_run_end([base, clipped, inner, closing], layers, 0) == 1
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
	assert chromium_svg_fill_run_end([first, opening, second, closing], layers, 0) == 4
	narrow := layout.PaintCommand{ ...second, clip_width: 10 }
	assert chromium_svg_fill_run_end([first, opening, narrow, closing], layers, 0) == 1
	translucent := layout.PaintCommand{
		...base
		svg_data: &layout.PaintSVGPathData{ ...base.svg_data, fill_opacity: 0.5 }
	}
	assert chromium_svg_fill_run_end([translucent], [0], 0) == 1
}

fn test_svg_translucent_fills_share_coverage_in_any_paint_order() {
	gradient := svg_gradient_group_test_command()
	solid := layout.PaintCommand{
		kind: 'draw_svg_path'
		color: 'black'
		svg_data: &layout.PaintSVGPathData{ path_data: gradient.svg_data.path_data }
	}
	layer := &layout.PaintVisualLayer{
		kind: .css_effect
		scope_id: 17
		opacity: 0.6
		svg_graphics_opacity: true
	}
	other := &layout.PaintVisualLayer{ ...*layer, scope_id: 18, opacity: 0.25 }
	begin := layout.PaintCommand{ kind: 'begin_css_effect_layer', visual_layer_data: layer }
	end := layout.PaintCommand{ kind: 'end_css_effect_layer', visual_layer_data: layer }
	begin2 := layout.PaintCommand{ ...begin, visual_layer_data: other }
	end2 := layout.PaintCommand{ ...end, visual_layer_data: other }
	faint := layout.PaintCommand{ ...solid, opacity: 0.6, group_opacity: 0.6 }
	tint := layout.PaintCommand{ ...gradient, opacity: 0.25, group_opacity: 0.25 }
	for commands in [
		[begin2, tint, end2, solid],
		[begin, faint, end, gradient],
		[begin, faint, end, begin2, tint, end2],
		[solid, begin2, tint, end2, solid],
		[solid, gradient, begin, faint, end, solid],
		[begin, faint, end, solid, begin2, tint, end2, gradient],
	] {
		layers := []int{len: commands.len, init: 1}
		assert chromium_svg_fill_run_end(commands, layers, 0) == commands.len
	}
	// A rejected next scope must leave both its boundaries to ordinary replay.
	prefix := [begin, faint, end, gradient, begin2, tint, end2]
	for changed in [4, 5, 6] {
		mut layers := []int{len: prefix.len, init: 1}
		layers[changed] = 2
		assert chromium_svg_fill_run_end(prefix, layers, 0) == 4
	}
	assert chromium_svg_fill_run_end(prefix[..6], []int{len: 6}, 0) == 4
	assert chromium_svg_fill_run_end([begin, faint, end2, gradient], [1, 1, 1, 1], 0) == 0
	assert chromium_svg_fill_run_end([begin, faint, end, solid], [1, 1, 1, 1], 0) == 4
	assert chromium_svg_fill_run_end([begin, faint, end], [1, 1, 1], 0) == 0
}

fn test_nested_svg_single_paint_folds_only_inside_balanced_parent() {
	outer := &layout.PaintVisualLayer{
		kind: .css_effect
		scope_id: 7
		opacity: 0.5
		svg_graphics_opacity: true
	}
	inner := &layout.PaintVisualLayer{ ...*outer, scope_id: 8, opacity: 0.25 }
	open := layout.PaintCommand{ kind: 'begin_css_effect_layer', visual_layer_data: outer }
	close := layout.PaintCommand{ kind: 'end_css_effect_layer', visual_layer_data: outer }
	begin := layout.PaintCommand{ ...open, visual_layer_data: inner }
	end := layout.PaintCommand{ ...close, visual_layer_data: inner }
	gradient := svg_gradient_group_test_command()
	child := layout.PaintCommand{ ...gradient, opacity: 0.125, group_opacity: 0.125 }
	sibling := layout.PaintCommand{ ...gradient, opacity: 0.5, group_opacity: 0.5 }
	layers := []int{len: 6, init: 1}
	for commands in [
		[open, begin, child, end, sibling, close],
		[open, sibling, begin, child, end, close],
	] {
		assert chromium_svg_fill_run_end(commands, layers, 0) == 0
		assert chromium_svg_fill_run_end(commands, layers, 1) == 5
		assert chromium_svg_run_surface(commands, 1) == .opacity_group
	}
	wrong := layout.PaintCommand{ ...gradient, opacity: 0.25, group_opacity: 0.25 }
	assert chromium_svg_fill_run_end([open, begin, wrong, end, sibling, close], layers, 1) == 1
	assert chromium_svg_fill_run_end([open, sibling, begin, child, end, end], layers, 1) == 1
}

fn test_svg_strokes_share_gradient_coverage_in_either_paint_order() {
	gradient := svg_gradient_group_test_command()
	stroke := layout.PaintCommand{
		kind: 'draw_svg_path'
		stroke_color: '#345'
		stroke_width: 1.5
		svg_data: &layout.PaintSVGPathData{
			path_data: [f32(0), 2, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0,
				1, 10, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0,
				1, 18, 10, 0, 0, 0, 0, 0, 0, 0, 0, 0,
				5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
		}
	}
	for pair in [[gradient, stroke], [stroke, gradient], [stroke, stroke]] {
		assert chromium_svg_fill_run_end(pair, [1, 1], 0) == 2
		assert chromium_svg_fill_run_end(pair, [1, 2], 0) == int(pair[0].svg_data.has_gradient_fill())
	}
	assert chromium_svg_fill_run_end([stroke], [1], 0) == 0
	dashed := layout.PaintCommand{
		...stroke
		svg_data: &layout.PaintSVGPathData{ ...stroke.svg_data, stroke_dasharray: [2.0, 1.0] }
	}
	assert chromium_svg_fill_run_end([gradient, dashed], [1, 1], 0) == 2
	gradient_stroke := layout.PaintCommand{
		...dashed
		stroke_color: ''
		svg_data: &layout.PaintSVGPathData{
			...dashed.svg_data
			svg_gradient_data: &layout.PaintSVGGradientData{
				stroke_linear_gradient: gradient.fill_linear_gradient()
			}
		}
	}
	assert chromium_svg_fill_run_end([gradient_stroke], [1], 0) == 1
	assert chromium_svg_fill_run_end([gradient, gradient_stroke], [1, 1], 0) == 2
	stroke_bounds := chromium_svg_batch_bounds(&dashed, 1) or { panic('missing stroke bounds') }
	gradient_bounds := chromium_svg_batch_bounds(&gradient_stroke, 1) or { panic('missing gradient bounds') }
	assert gradient_bounds == stroke_bounds
	for barrier in [
		layout.PaintCommand{ ...stroke, stroke_width: 0 },
		layout.PaintCommand{ ...gradient_stroke, stroke_color: '#345' },
		layout.PaintCommand{ ...gradient_stroke, stroke_width: 0 },
		layout.PaintCommand{ ...gradient_stroke, svg_data: &layout.PaintSVGPathData{
			...gradient_stroke.svg_data
			non_scaling_stroke: true
			path_transform: [f64(1), 2, 2, 4, 10, 20]!
		} },
		layout.PaintCommand{ ...stroke, has_clip: true, clip_width: 5, clip_height: 5 },
		layout.PaintCommand{ ...stroke, svg_data: &layout.PaintSVGPathData{
			...stroke.svg_data
			non_scaling_stroke: true
			path_transform: [f64(1), 0, 0, 0, 10, 20]!
		} },
		layout.PaintCommand{ ...stroke, svg_data: &layout.PaintSVGPathData{
			...stroke.svg_data
			stroke_dasharray: [2.0]
		} },
	] {
		assert chromium_svg_fill_run_end([gradient, barrier], [1, 1], 0) == 1
	}
}

fn test_svg_stroke_opacity_keeps_parent_raster_and_adjacent_gradient() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}</style>
		<svg width="18.75" height="18.75" viewBox="0 0 20 20">
		<linearGradient id="g"><stop stop-color="gold"/><stop offset="1" stop-color="orange"/></linearGradient>
		<path fill="url(#g)" d="M2 10L10 2L18 10L10 18Z"/>
		<g opacity=".6"><path fill="none" stroke="#345" stroke-width="1.5" stroke-opacity=".5"
		d="M2 10L10 2L18 10L10 18Z"/></g></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut groups := 0
	for i, command in commands {
		if command.kind != 'begin_css_effect_layer' { continue }
		groups++
		assert plan.command_layers[i - 1] == plan.command_layers[i]
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i - 1) == i + 3
		assert commands[i + 1].svg_data.stroke_opacity == 0.5
	}
	assert groups == 1
}

fn test_svg_combined_fill_and_stroke_share_coverage_in_paint_order() {
	gradient := svg_gradient_group_test_command()
	solid := layout.PaintCommand{
		kind: 'draw_svg_path'
		color: '#f00'
		svg_data: &layout.PaintSVGPathData{ path_data: gradient.svg_data.path_data }
	}
	for base in [solid, gradient] {
		for stroke_first in [false, true] {
			path := layout.PaintCommand{
				...base
				stroke_color: '#345'
				stroke_width: 1.5
				svg_data: &layout.PaintSVGPathData{
					...base.svg_data
					stroke_first: stroke_first
					stroke_dasharray: [2.0, 1.0]
					stroke_dashoffset: 0.25
					stroke_opacity: 0.75
					fill_opacity: 0.5
				}
			}
			assert chromium_svg_fill_run_end([path], [1], 0) == 1
			assert chromium_svg_fill_run_end([solid, path, gradient], [1, 1, 1], 0) == 3
			assert chromium_svg_fill_run_end([path, solid], [1, 2], 0) == 1
			mut colors := PaintColorCache{}
			mut paths := []C.VoxGraphitePath{}
			mut stops := [][]f32{}
			assert colors.append_chromium_svg_paints(&path, 1, mut paths, mut stops)
			assert paths.len == 2
			fill := paths[int(stroke_first)]
			stroke := paths[1 - int(stroke_first)]
			assert fill.stroke == 0 && fill.dash_count == 0 && fill.opacity == 0.5
			assert fill.gradient == int(base.color == '')
			assert fill.gradient == 1 || fill.red == 255
			assert stroke.stroke == 1 && stroke.gradient == 0 && stroke.opacity == 0.75
			assert stroke.red == 51 && stroke.stroke_width == 1.5
			assert stroke.dash_count == 2 && stroke.dash_offset == 0.25
			assert voidptr(stroke.dash_intervals) == path.svg_data.stroke_dasharray.data
			assert voidptr(fill.segments) == voidptr(stroke.segments)
		}
	}
}

fn test_svg_combined_path_keeps_opacity_on_the_composited_layer() {
	mut document := html.parse_document('<!doctype html><svg width="20" height="20">
		<linearGradient id="g"><stop stop-color="gold"/></linearGradient>
		<path fill="url(#g)" stroke="#345" opacity=".5" paint-order="stroke fill"
			d="M2 10L10 2L18 10L10 18Z"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut groups := 0
	for i, command in commands {
		if command.kind != 'begin_css_effect_layer' { continue }
		groups++
		assert commands[i + 1].svg_data.stroke_first
		assert !chromium_svg_foldable_fill(commands, plan.command_layers, i, 1)
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i) == i
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i + 1) == i + 2
	}
	assert groups == 1
}

fn test_svg_gradient_strokes_use_their_own_stops_and_stroke_geometry() {
	mut document := html.parse_document('<!doctype html><svg width="20" height="20">
		<linearGradient id="line"><stop stop-color="red"/></linearGradient>
		<radialGradient id="spot"><stop stop-color="blue"/></radialGradient>
		<path d="M2 10L10 2L18 10L10 18Z" fill="url(#spot)" stroke="url(#line)"
			stroke-width="1.5" stroke-opacity=".75" fill-opacity=".25" stroke-linecap="square"
			stroke-dasharray="2 1" stroke-dashoffset=".5" paint-order="stroke fill"/>
		<path d="M2 10L10 2L18 10L10 18Z" fill="red" stroke="url(#spot)"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
		.filter(it.kind == 'draw_svg_path')
	assert commands.len == 2
	assert chromium_svg_fill_run_end(commands, [0, 0], 0) == 2
	assert chromium_svg_fill_run_end(commands, [0, 1], 0) == 1
	mut colors := PaintColorCache{}
	mut paths := []C.VoxGraphitePath{}
	mut stops := [][]f32{}
	for command in commands {
		assert colors.append_chromium_svg_paints(&command, 1, mut paths, mut stops)
	}
	assert paths.len == 4 && stops.len == 3
	assert paths[0].stroke == 1 && paths[0].gradient == 1 && paths[0].opacity == 0.75
	assert paths[0].line_cap == 2 && paths[0].stroke_width == 1.5
	assert paths[0].dash_count == 2 && paths[0].dash_offset == 0.5
	assert voidptr(paths[0].dash_intervals) == commands[0].svg_data.stroke_dasharray.data
	assert paths[1].stroke == 0 && paths[1].gradient == 2 && paths[1].opacity == 0.25
	assert paths[1].dash_count == 0 && voidptr(paths[1].segments) == voidptr(paths[0].segments)
	assert voidptr(paths[0].stops) == stops[0].data && stops[0][0] == 1
	assert voidptr(paths[1].stops) == stops[1].data && stops[1][2] == 1
	assert paths[2].stroke == 0 && paths[2].gradient == 0 && paths[2].red == 255
	assert paths[3].stroke == 1 && paths[3].gradient == 2
}

fn test_svg_gradient_stroke_folds_only_single_paint_graphics_opacity() {
	mut document := html.parse_document('<!doctype html><svg width="20" height="20">
		<linearGradient id="g"><stop stop-color="gold"/></linearGradient>
		<path d="M2 10L10 2L18 10Z" fill="black"/>
		<g opacity=".5"><path d="M2 10L10 2L18 10Z" fill="none" stroke="url(#g)"
			stroke-opacity=".5" stroke-dasharray="2 1"/></g>
		<g opacity=".5"><path d="M2 10L10 2L18 10Z" fill="black" stroke="url(#g)"/></g></svg>')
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
			assert chromium_svg_fill_run_end(commands, plan.command_layers, i - 1) == i + 3
			assert chromium_svg_fill_run_end(commands, plan.command_layers, i) == i + 3
			mut stops := [][]f32{}
			paint := chromium_svg_gradient_path(&commands[i + 1], true, command.visual_layer().opacity,
				mut stops) or { panic('missing stroke') }
			assert paint.opacity == 0.25
		} else {
			assert !chromium_svg_foldable_fill(commands, plan.command_layers, i, 1)
			assert chromium_svg_fill_run_end(commands, plan.command_layers, i + 1) == i + 2
		}
	}
	assert groups == 2
}

fn test_non_scaling_svg_gradient_follows_centerline_without_transforming_fill_twice() {
	base := svg_gradient_group_test_command()
	gradient := painting.SVGLinearGradientPaintStyle{
		gradient: painting.SVGGradientPaintStyle{
			color_stops: [painting.ColorStop{ color: painting.Color{255, 0, 0, 255} }]
			gradient_transform: painting.Affine{3, 0, 0, 4, 5, 6}
		}
	}
	command := layout.PaintCommand{
		...base
		transform: [f64(1), 0, 0, 1, 10, 20]!
		stroke_width: 1.25
		svg_data: &layout.PaintSVGPathData{
			...base.svg_data
			path_transform: [f64(0), 2, -3, 0, 1, 2]!
			non_scaling_stroke: true
			stroke_first: true
			stroke_dasharray: [2.5, 1.25]
			stroke_dashoffset: -0.5
			svg_gradient_data: &layout.PaintSVGGradientData{
				stroke_linear_gradient: gradient
				fill_linear_gradient: gradient
			}
		}
	}
	assert chromium_svg_fill_run_end([command], [1], 0) == 1
	mut colors := PaintColorCache{}
	mut paths := []C.VoxGraphitePath{}
	mut stops := [][]f32{}
	assert colors.append_chromium_svg_paints(&command, 1, mut paths, mut stops)
	assert paths.len == 2
	assert paths[0].stroke == 1 && paths[0].non_scaling_stroke == 1
	assert paths[0].stroke_width == 1.25 && paths[0].dash_offset == -0.5
	assert paths[0].dash_count == 2 && voidptr(paths[0].dash_intervals) == command.svg_data.stroke_dasharray.data
	assert paths[0].gradient_matrix == [f32(0), -12, -7, 6, 0, 32, 0, 0, 1]!
	assert paths[1].stroke == 0 && paths[1].non_scaling_stroke == 0
	assert paths[1].gradient_matrix == [f32(3), 0, 5, 0, 4, 6, 0, 0, 1]!
}

fn test_non_scaling_svg_stroke_preserves_single_graphics_opacity_surface() {
	mut document := html.parse_document('<!doctype html><svg width="40" height="40" viewBox="0 0 20 20">
		<path fill="black" d="M2 10L10 2L18 10Z"/>
		<g opacity=".5"><path fill="none" stroke="red" vector-effect="non-scaling-stroke"
			d="M2 10L10 2L18 10Z"/></g></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut groups := 0
	for i, command in commands {
		if command.kind != 'begin_css_effect_layer' { continue }
		groups++
		assert commands[i + 1].svg_data.non_scaling_stroke
		assert !chromium_svg_foldable_fill(commands, plan.command_layers, i, 1)
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i) == i
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i + 1) == i + 2
	}
	assert groups == 1
}

fn test_isolated_svg_gradient_keeps_tile_sampling_before_non_scaling_stroke_layer() {
	mut document := html.parse_document('<!doctype html><svg width="18.75" height="18.75" viewBox="0 0 20 20">
		<radialGradient id="g"><stop stop-color="red"/><stop offset="1" stop-color="blue"/></radialGradient>
		<path fill="url(#g)" d="M2 10L10 2L18 10L10 18Z"/>
		<g opacity=".6"><path fill="none" stroke="#345" vector-effect="non-scaling-stroke"
			stroke-dasharray="2.3 1.2" d="M2 10L10 2L18 10L10 18Z"/></g></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut groups := 0
	for i, command in commands {
		if command.kind != 'begin_css_effect_layer' { continue }
		groups++
		assert commands[i - 1].fill_radial_gradient() != none
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i - 1) == i
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i) == i
		assert chromium_svg_fill_run_end(commands, plan.command_layers, i + 1) == i + 2
	}
	assert groups == 1
}

fn test_svg_batch_preserves_transformed_rounded_clips_and_stops_at_different_corners() {
	base := svg_gradient_group_test_command()
	clip := layout.PaintClip{
		rect: layout.LayoutRect{2, 4, 10, 12}
		corner_radii: layout.BoxRadii{
			top_left: layout.CornerRadius{1.25, 2}
			top_right: layout.CornerRadius{3, 2.5}
			bottom_right: layout.CornerRadius{4, 3}
			bottom_left: layout.CornerRadius{2, 1}
		}
		transform: [f64(2), 0, 0, 3, 1.5, -2]!
	}
	first := layout.PaintCommand{
		...base
		has_clip: true
		clip_x: 6
		clip_y: 12
		clip_width: 18
		clip_height: 30
		clip_list: &layout.PaintClipList{ items: [clip] }
	}
	clips := chromium_svg_batch_clips(&first) or { panic('missing rounded clip') }
	assert clips.len == 1
	assert clips[0] == [f32(5.5), 10, 20, 36, 2.5, 6, 6, 7.5, 8, 9, 4, 3]!
	duplicate := layout.PaintCommand{
		...first
		clip_list: &layout.PaintClipList{ items: [clip, layout.PaintClip{}, clip] }
	}
	assert chromium_svg_fill_run_end([first, duplicate], [0, 0], 0) == 2
	assert chromium_svg_opacity_clip_contains_fill(&first, &duplicate)
	other := layout.PaintClip{
		...clip
		corner_radii: layout.BoxRadii{ top_left: layout.CornerRadius{3, 3} }
	}
	changed := layout.PaintCommand{ ...first, clip_list: &layout.PaintClipList{ items: [other] } }
	assert chromium_svg_fill_run_end([first, changed], [0, 0], 0) == 1
	assert !chromium_svg_opacity_clip_contains_fill(&first, &changed)
	nested := layout.PaintCommand{ ...first, clip_list: &layout.PaintClipList{ items: [clip, other] } }
	copied := layout.PaintCommand{ ...first, clip_list: &layout.PaintClipList{ items: [clip, other, other] } }
	stack := chromium_svg_batch_clips(&nested) or { panic('missing nested clips') }
	assert stack.len == 2
	assert stack[0] == clips[0]
	assert stack[1] == [f32(5.5), 10, 20, 36, 6, 9, 0, 0, 0, 0, 0, 0]!
	assert chromium_svg_fill_run_end([nested, copied, first], [0, 0, 0], 0) == 2
	assert chromium_svg_opacity_clip_contains_fill(&nested, &copied)
	assert !chromium_svg_opacity_clip_contains_fill(&nested, &first)
	for invalid in [
		layout.PaintClip{ ...clip, rect: layout.LayoutRect{2, 4, 0, 12} },
		layout.PaintClip{ ...clip, is_svg_mask: true },
		layout.PaintClip{ ...clip, is_path: true },
		layout.PaintClip{ ...clip, transform: [f64(1), 0.25, 0, 1, 0, 0]! },
		layout.PaintClip{ ...clip, transform: [f64(-1), 0, 0, 1, 0, 0]! },
	] {
		path := layout.PaintCommand{ ...first, clip_list: &layout.PaintClipList{ items: [clip, invalid] } }
		assert chromium_svg_fill_run_end([path], [0], 0) == 0
	}
	stroke := layout.PaintCommand{
		...first
		stroke_color: '#345'
		stroke_width: 1.25
		svg_data: &layout.PaintSVGPathData{ path_data: first.svg_data.path_data }
	}
	assert chromium_svg_fill_run_end([first, stroke], [0, 1], 0) == 1
	assert chromium_svg_fill_run_end([first, stroke], [0, 1], 1) == 2
}

fn test_svg_nested_non_scaling_stroke_joins_parent_with_split_run_fallback() {
	mut document := html.parse_document('<!doctype html><svg width="34" height="34" viewBox="0 0 20 20">
		<linearGradient id="g"><stop stop-color="gold"/><stop offset="1" stop-color="orange"/></linearGradient>
		<g opacity=".6">
			<path fill="url(#g)" d="M2 10L10 2L18 10Z"/>
			<g opacity=".5"><path fill="none" stroke="url(#g)" vector-effect="non-scaling-stroke"
				stroke-width="1.25" d="M2 10L10 2L18 10Z"/></g>
			<path fill="none" stroke="#345" stroke-width="1.25" stroke-dasharray="2.3 1.2"
				d="M2 10L10 18L18 10Z"/>
		</g></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut paths := 0
	for i, command in commands {
		end := chromium_svg_fill_run_end(commands, plan.command_layers, i)
		if command.kind != 'draw_svg_path' {
			assert end == i
			continue
		}
		paths++
		assert chromium_svg_run_surface(commands, i) == .opacity_group
		if paths == 1 {
			assert chromium_svg_nested_group_end(commands, plan.command_layers, i) == i + 5
		} else {
			assert chromium_svg_nested_group_end(commands, plan.command_layers, i) == i
		}
		assert end == i + 1
		if paths == 2 {
			assert command.svg_data.non_scaling_stroke
			assert command.group_opacity == commands[i - 3].visual_layer().opacity * 0.5
		} else if paths == 3 {
			assert command.svg_data.stroke_dasharray.len == 2
			assert !command.svg_data.has_gradient_stroke()
		}
	}
	assert paths == 3
}

fn test_nested_svg_batches_require_balanced_scopes_on_one_raster_layer() {
	outer := &layout.PaintVisualLayer{
		kind: .css_effect
		scope_id: 1
		opacity: 0.5
		svg_graphics_opacity: true
	}
	inner := &layout.PaintVisualLayer{ ...*outer, scope_id: 2, opacity: 0.25 }
	open := layout.PaintCommand{ kind: 'begin_css_effect_layer', visual_layer_data: outer }
	close := layout.PaintCommand{ kind: 'end_css_effect_layer', visual_layer_data: outer }
	begin := layout.PaintCommand{ ...open, visual_layer_data: inner }
	end := layout.PaintCommand{ ...close, visual_layer_data: inner }
	gradient := svg_gradient_group_test_command()
	child := layout.PaintCommand{ ...gradient, opacity: 0.125, group_opacity: 0.125 }
	commands := [open, begin, child, child, end, close]
	layers := []int{len: commands.len, init: 1}
	assert chromium_svg_fill_run_end(commands, layers, 2) == 4
	assert chromium_svg_nested_group_end(commands, layers, 1) == 1
	parent := layout.PaintCommand{ ...gradient, opacity: 0.5, group_opacity: 0.5 }
	both := layout.PaintCommand{ ...child, stroke_color: '#345', stroke_width: 1 }
	for group in [
		[open, begin, child, child, end, parent, close],
		[open, parent, begin, both, end, close],
		[open, begin, both, end, begin, child, end, close],
		[open, begin, both, end, begin, both, end, close],
	] {
		mut same := []int{len: group.len}
		assert chromium_svg_nested_group_end(group, same, 1) == group.len - 1
		assert chromium_svg_run_surface(group, 1) == .opacity_group
		for i in 0 .. group.len {
			same[i] = 1
			assert chromium_svg_nested_group_end(group, same, 1) == 1
			same[i] = 0
		}
	}
	for group in [
		[open, parent, begin, child, end, close],
		[open, parent, begin, both, close, end],
		[open, parent, begin, both, end],
		[open, parent, begin, both, child, end, end],
		[open, parent, begin, both, parent, end, close],
		[open, parent, begin, both, end, begin, end, close],
		[open, parent, begin, both, end, layout.PaintCommand{kind: 'draw_text'}, close],
		[open, parent, begin, layout.PaintCommand{ ...both, has_clip: true, clip_width: 8,
			clip_height: 8 }, end, close],
	] {
		assert chromium_svg_nested_group_end(group, []int{len: group.len}, 1) == 1
	}

	// A third, single-paint group can fold into the inner run. Both
	// enclosing surfaces still apply their opacity at their own ends.
	third := &layout.PaintVisualLayer{ ...*outer, scope_id: 3 }
	tint := layout.PaintCommand{ ...gradient, opacity: 0.0625, group_opacity: 0.0625 }
	deep := [open, begin, child, layout.PaintCommand{ ...open, visual_layer_data: third },
		tint, layout.PaintCommand{ ...close, visual_layer_data: third }, end, close]
	assert chromium_svg_fill_run_end(deep, []int{len: deep.len}, 2) == 6
	assert chromium_svg_nested_group_end(deep, []int{len: deep.len}, 1) == 1
	// A second paint in the innermost scope needs its own opacity surface.
	mut overlap := deep.clone()
	overlap.insert(5, tint)
	mut shared := []int{len: overlap.len}
	assert chromium_svg_nested_group_end(overlap, shared, 1) == overlap.len - 1
	shared[5] = 1
	assert chromium_svg_nested_group_end(overlap, shared, 1) == 1
	shared[5] = 0
	overlap[6] = end
	assert chromium_svg_nested_group_end(overlap, shared, 1) == 1

	for i in [0, 1, 3, 4, 5] {
		mut split := layers.clone()
		split[i] = 2
		assert chromium_svg_fill_run_end(commands, split, 2) == 2
	}
	wrong := layout.PaintCommand{ ...child, opacity: 0.1, group_opacity: 0.1 }
	blend := &layout.PaintVisualLayer{ ...*outer, blend_mode: .multiply }
	for invalid in [
		[open, begin, child, child, close, end],
		[open, begin, child, child, end, end],
		[open, begin, wrong, wrong, end, close],
		[layout.PaintCommand{ ...open, visual_layer_data: blend }, begin, child, child, end, close],
	] {
		assert chromium_svg_fill_run_end(invalid, layers, 2) == 2
	}
	assert chromium_svg_fill_run_end(commands[..5], layers[..5], 2) == 2
}

fn test_svg_nested_opacity_scopes_share_the_first_paint_and_keep_its_clip() {
	mut document := html.parse_document('<!doctype html><div style="width:34px;height:34px;
		overflow:hidden;border-radius:50%"><svg width="34" height="34" viewBox="0 0 20 20">
		<g opacity=".6"><g opacity=".5"><g opacity=".7">
			<path fill="#abc" stroke="#345" d="M1 1H19V19H1Z"/>
			</g><path fill="red" d="M1 1H19V19Z"/></g>
			<path fill="#123" d="M1 1V19H19Z"/></g>
		</svg></div>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 300, 200)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
	plan := layout.chromium_raster_layer_plan(document, commands, 1)
	mut first := -1
	for i, command in commands {
		if command.kind == 'draw_svg_path' {
			first = i
			break
		}
	}
	assert first >= 3
	start := first - 2
	end := chromium_svg_nested_group_end(commands, plan.command_layers, start)
	assert end == first + 5
	assert chromium_svg_run_surface(commands, start) == .opacity_group
	assert chromium_svg_first_path(commands, start, end) == first
	clips := chromium_svg_batch_clips(&commands[first]) or { panic('missing clip') }
	assert clips.len == 1
	viewport := chromium_svg_run_viewport(commands, start, end, 1) or { panic('missing batch') }
	ink := chromium_svg_run_viewport(commands, first, end, 1) or { panic('missing paint') }
	assert viewport == ink
}
