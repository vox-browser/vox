module main

import html
import layout

fn test_root_raster_uses_scrollable_overflow_without_shadow_ink() {
	for width in [1280, 1400] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}div{width:${width}px;height:2000px;box-shadow:0 0 150px red}</style><div></div>')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		_ = layout.layout_document_typed_in_viewport(document, 1280, 800)
		extent := chromium_root_raster_extent(document) or { panic('missing root scrolling bounds') }
		assert extent.x + extent.width == width
		assert extent.y + extent.height == 2000
		list := document.record_display_list() or { panic('missing paint') }
		commands := layout.display_list_commands(list)
		plan := layout.chromium_raster_layer_plan(document, commands, 1)
		assert plan.layers[0].bounds.x + plan.layers[0].bounds.width > width
		mut storage := ChromiumMSAAStorage{}
		storage.update_for_device_viewport(commands, plan, 1280, 800, 1280, 800,
			0, 1, extent)
		assert storage.grids[0].tile_width == if width == 1280 { 1280 } else { 672 }
		assert storage.grids[0].columns == if width == 1280 { 1 } else { 3 }
	}
}

fn test_root_raster_extent_does_not_change_independent_surfaces() {
	plan := layout.ChromiumRasterLayerPlan{
		layers:         [
			layout.ChromiumRasterLayer{ bounds: layout.LayoutRect{ width: 1364, height: 2000 } },
			layout.ChromiumRasterLayer{ bounds: layout.LayoutRect{ width: 900, height: 400 } },
		]
		command_layers: []int{}
	}
	mut storage := ChromiumMSAAStorage{}
	storage.update_for_device_viewport([], plan, 1280, 800, 1280, 800, 0, 1,
		layout.LayoutRect{ width: 1280, height: 2000 })
	assert storage.grids[0].tile_width == 1280
	assert storage.grids[0].columns == 1
	assert storage.grids[1].tile_width == 960
	assert storage.grids[1].columns == 1
}

fn test_root_raster_scales_scrollable_overflow_once_at_device_density() {
	for width in [800, 960] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}div{width:${width}px;height:900px}</style><div></div>')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		document.set_layout_coordinate_scale(2)
		_ = layout.layout_document_typed_in_viewport(document, 800, 600)
		extent := chromium_root_raster_extent(document) or { panic('missing root scrolling bounds') }
		assert extent.x + extent.width == width
		assert extent.y + extent.height == 900
		plan := layout.ChromiumRasterLayerPlan{ layers: [layout.ChromiumRasterLayer{}] }
		mut storage := ChromiumMSAAStorage{}
		storage.update_for_device_viewport([], plan, 800, 600, 1600, 1200, 0, 2, extent)
		assert storage.grids[0].columns == if width == 800 { 1 } else { 3 }
		assert storage.grids[0].rows == 6
	}
}

fn test_root_raster_ignores_only_unpainted_horizontal_overflow() {
	// Chromium 157 at 800x600. A split at x=415 changes the filter's
	// sampling footprint only when the overflow contains actual paint.
	mut plan := layout.ChromiumRasterLayerPlan{}
	mut storage := ChromiumMSAAStorage{}
	for extra in ['', '<b style="position:absolute;left:870px;top:24px;width:20px;height:20px;background:red"></b>',
		'<section style="width:1500px;height:1px;background:red"></section>'] {
		mut document := html.parse_document('<!doctype html><style>body{width:1600px;margin:0;background:#fea}
			div{position:absolute;left:369px;top:199px;width:63px;height:52px;background:blue;
			filter:blur(7.359375px) drop-shadow(5px -4px 2px black)}</style><div></div>${extra}')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		_ = layout.layout_document_typed_in_viewport(document, 800, 600)
		list := document.record_display_list() or { panic('missing paint') }
		commands := layout.display_list_commands(list)
		extent := chromium_root_raster_extent(document) or { panic('missing root scrolling bounds') }
		assert extent.width == 1600
		layout.update_chromium_raster_layer_plan_for_viewport(document, commands, 1,
			layout.LayoutRect{0, 0, 800, 600}, mut plan)
		storage.update_for_device_viewport(commands, plan, 800, 600, 800, 600, 0, 1, extent)
		expected_width := if extra == '' { 832 } else { 416 }
		expected_columns := if extra == '' { 1 } else { 4 }
		assert storage.grids[0].tile_width == expected_width, extra
		assert storage.grids[0].columns == expected_columns, extra
		assert storage.grids[0].rows == 3
	}
}
