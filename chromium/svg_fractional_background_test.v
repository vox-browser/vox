module main

import dom
import css
import html
import layout
import encoding.base64
import painting

fn fractional_svg_background_test_command(svg string, size string, width string, height string) (layout.PaintCommand, &dom.Document) {
	url := 'data:image/svg+xml;base64,' + base64.encode_str(svg)
	mut document := html.parse_document('<!doctype html><style>body{margin:0}div{width:${width}px;height:${height}px;background-image:url("${url}");background-size:${size}}</style><div></div>')
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 1024, 768)
	for command in layout.display_list_commands(document.record_display_list() or { panic('paint') }) {
		if command.kind == 'draw_background_image' { return command, document }
	}
	panic('background')
}

fn test_svg_cover_picture_keeps_fractional_container_geometry() {
	command, mut document := fractional_svg_background_test_command('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 562 316"><rect width="562" height="316" fill="#f8f8f8"/><path d="M227 108H327V208H227Z" fill="#b1b1b1"/></svg>', 'cover', '245.125', '137.875')
	defer { document.finalize() }
	pattern := chromium_svg_fractional_background(&command) or { panic('picture pattern') }
	assert pattern.commands.len == 2
	assert pattern.tile.width >= 245.125 && pattern.tile.height >= 137.875
	assert pattern.tile.height == 137.875
	image := command.image_data.background_svg_document or { panic('SVG document') }
	assert image.viewport_rect().width == pattern.tile.width
	assert image.viewport_rect().height == pattern.tile.height
	// Internal SVG curves affect the shader image, not adjacent parent images.
	assert chromium_svg_background_msaa_rects(command).len == 0
	automatic, mut auto_document := fractional_svg_background_test_command('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 562 316"><rect width="562" height="316" fill="#f8f8f8"/></svg>', 'auto', '245.125', '137.875')
	defer { auto_document.finalize() }
	assert chromium_svg_fractional_background(&automatic) != none
	assert chromium_svg_background_msaa_rects(automatic).len == 0
}

fn test_svg_cover_pattern_retains_effect_clip_and_unsupported_shape_fallbacks() {
	command, mut document := fractional_svg_background_test_command('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="12"><rect width="20" height="12" fill="#f8f8f8"/></svg>', 'cover', '40.125', '24.125')
	defer { document.finalize() }
	assert chromium_svg_fractional_background(&command) != none
	for changed in [layout.PaintCommand{ ...command, opacity: .5 },
		layout.PaintCommand{ ...command, group_opacity: .5 }, layout.PaintCommand{ ...command, blur: 1 },
		layout.PaintCommand{ ...command, apply_force_dark_to_image: true },
		layout.PaintCommand{ ...command, image_data: &layout.PaintImageData{ ...command.image_data, background_blend_mode: .multiply } },
		layout.PaintCommand{ ...command, image_data: &layout.PaintImageData{ ...command.image_data, image_attachment: 'fixed' } },
		layout.PaintCommand{ ...command, image_data: &layout.PaintImageData{ ...command.image_data, image_clip_radii: layout.BoxRadii{ top_left: layout.CornerRadius{4, 4} } } }] {
		assert chromium_svg_fractional_background(&changed) == none
	}
	for svg in [
		'<svg xmlns="http://www.w3.org/2000/svg" width="20" height="12"><path d="M2 2L18 10" stroke="black"/></svg>',
		'<svg xmlns="http://www.w3.org/2000/svg" width="20" height="12"><defs><linearGradient id="g"><stop stop-color="red"/><stop offset="1" stop-color="blue"/></linearGradient></defs><rect width="20" height="12" fill="url(#g)"/></svg>',
	] {
		other, mut owner := fractional_svg_background_test_command(svg, 'cover', '40.125', '24.125')
		assert chromium_svg_fractional_background(&other) == none
		owner.finalize()
	}
}

fn test_ordinary_svg_background_paths_keep_the_parent_multisample_policy() {
	command, mut document := fractional_svg_background_test_command('<svg xmlns="http://www.w3.org/2000/svg" width="20" height="12"><path d="M2 2L18 6L2 10Z" fill="black"/></svg>', '20px 12px', '40', '24')
	defer { document.finalize() }
	assert chromium_svg_fractional_background(&command) == none
	assert chromium_svg_background_msaa_rects(command).len > 0
}

fn test_static_svg_background_tiles_match_caller_plans_and_survive_range_join() {
	$if macos && prealloc {
		svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 12"><path d="M2 2L18 6L2 10Z" fill="black"/></svg>'
		source := 'data:image/svg+xml;base64,' + base64.encode_str(svg)
		mut document := html.parse_document('<style>body{margin:0}div{width:40.125px;height:24.125px;background-image:url("${source}");background-size:cover}</style><div></div>')
		defer {
			document.finalize()
			document.release_native_storage()
		}
		document.set_font_rendering_policy(.chromium)
		document.enable_native_storage()
		layout.enable_native_paint_tree_storage(document)
		layout.enable_native_static_svg_backgrounds(document)
		mut scope := document.enter_native_storage()
		_ = layout.layout_document_typed_in_viewport(document, 800, 600)
		recording := layout.display_list_commands(document.record_display_list() or { panic('missing recording') })
		scope.finish()
		leaf := recording.filter(it.kind == 'draw_background_image').first()
		image := leaf.image_data
		assert image.background_static_svg_resource != none
		background := image.background_layer_data or { panic('missing typed sizing') }
		local := layout.PaintCommand{ ...leaf, image_scroll_offset_x: 7.75, image_scroll_offset_y: 3.5,
			image_data: &layout.PaintImageData{ ...image, image_attachment: 'local',
				background_layer_data: &layout.PaintBackgroundLayerData{ ...background,
					layer: css.BackgroundLayerData{ ...background.layer, attachment: .local } } } }
		relative := layout.PaintCommand{ ...leaf, image_data: &layout.PaintImageData{ ...image,
			background_layer_data: &layout.PaintBackgroundLayerData{ ...background,
				layer: css.BackgroundLayerData{ ...background.layer,
					position_x: css.LengthPercentage.from_length(css.Length.new(1, .em)) } } } }
		outside := layout.PaintCommand{ ...leaf, transform: [f64(1), 0, 0, 1, 0, 1000]! }
		commands := [leaf, relative, local, outside]
		mut batch := new_paint_canvas_bounds_batch(commands, 2, 0, 800, 600,
			prepare_svg_background_tiles: true)
		batch.submit(replay_ranges: true)
		assert batch.background_lanes == 2 && batch.begin_replay(true)
		for index, command in commands {
			_ = batch.replay_bounds_at(index)
			prepared := batch.svg_background_tiles_at(index)
			if index == 1 || index == 3 {
				assert prepared == unsafe { nil }
				continue
			}
			assert prepared != unsafe { nil }
			data := command.image_data
			natural := svg_background_natural_metrics(data) or { panic('missing SVG dimensions') }
			expected_background := data.background_layer_data or { panic('missing CSS layer') }
			layer := expected_background.resolve_image(data.image_url,
				painting.Rect{command.x, command.y, command.width, command.height}, natural) or { panic('missing layer') }
			clip := painting.Rect{data.image_clip_x, data.image_clip_y, data.image_clip_width, data.image_clip_height}
			plan := painting.background_tile_plan(layer,
				painting.Point{command.image_scroll_offset_x, command.image_scroll_offset_y}, clip)
			assert prepared.clip == clip
			assert prepared.layer == layer
			assert prepared.plan == plan
			assert prepared.single_picture == chromium_svg_background_single_picture(plan, clip)
		}
		_ = batch.finish(true)
		serial := chromium_svg_fractional_background(&leaf) or { panic('missing serial picture') }
		worker := chromium_svg_fractional_background(&leaf, tiles: batch.svg_background_tiles_at(0)) or { panic('missing prepared picture') }
		assert worker.tile == serial.tile && worker.clip == serial.clip
		assert worker.commands.data == serial.commands.data
	}
}
