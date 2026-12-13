module main

import css
import layout
import os
import painting

const parallel_svg_background_tiles = os.getenv('VOX_PARALLEL_SVG_BACKGROUND_TILES') == '1'
const svg_background_tiles_diagnostics = os.getenv('VOX_SVG_BACKGROUND_TILES_DIAGNOSTICS') == '1'
const svg_background_tiles_command_limit = 4096

struct SVGBackgroundTiles {
	layer            painting.ResolvedBackgroundLayer
	plan             painting.BackgroundTilePlan
	clip             painting.Rect
	single_picture   bool
	intrinsic_width  f32
	intrinsic_height f32
	ready            bool
}

fn svg_background_worker_length(value css.LengthPercentage) bool {
	return value.is_percentage() || (value.is_length() && value.length().is_absolute())
}

fn svg_background_worker_size(value css.LengthPercentageOrAuto) bool {
	return value.is_auto() || svg_background_worker_length(value.length_percentage())
}

fn static_svg_background_tiles(command &layout.PaintCommand) SVGBackgroundTiles {
	if command.kind != 'draw_background_image' || command.image_data == unsafe { nil }
		|| command.checkbox_theme_data != unsafe { nil } || command.scrollbar_axis != '' {
		return SVGBackgroundTiles{}
	}
	image := command.image_data
	resource := image.background_static_svg_resource or { return SVGBackgroundTiles{} }
	background := image.background_layer_data or { return SVGBackgroundTiles{} }
	// Relative units may record dependencies or consult the document. Only
	// absolute lengths, percentages and auto use immutable sizing inputs.
	style := background.layer
	if !svg_background_worker_length(style.position_x) || !svg_background_worker_length(style.position_y)
		|| (style.size_type == .length_percentage && (!svg_background_worker_size(style.size_x)
		|| !svg_background_worker_size(style.size_y))) {
		return SVGBackgroundTiles{}
	}
	if command.width <= 0 || command.height <= 0 || image.image_clip_width <= 0
		|| image.image_clip_height <= 0 {
		return SVGBackgroundTiles{}
	}
	area := painting.Rect{command.x, command.y, command.width, command.height}
	natural := resource.natural_metrics()
	concrete := css.run_default_sizing_algorithm(none, none, natural,
		css.CSSPixelSize.new(css.CSSPixels.nearest_value_for(area.width),
			css.CSSPixels.nearest_value_for(area.height)))
	width := f32(concrete.width().to_double())
	height := f32(concrete.height().to_double())
	if width <= 0 || height <= 0 { return SVGBackgroundTiles{} }
	layer := background.resolve_image(image.image_url, area, natural) or { return SVGBackgroundTiles{} }
	clip := painting.Rect{image.image_clip_x, image.image_clip_y, image.image_clip_width, image.image_clip_height}
	plan := painting.background_tile_plan(layer,
		painting.Point{command.image_scroll_offset_x, command.image_scroll_offset_y}, clip)
	return SVGBackgroundTiles{
		layer: layer
		plan: plan
		clip: clip
		single_picture: chromium_svg_background_single_picture(plan, clip)
		intrinsic_width: width
		intrinsic_height: height
		ready: true
	}
}
