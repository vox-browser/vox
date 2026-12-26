module main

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
