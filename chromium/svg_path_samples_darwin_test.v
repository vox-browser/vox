// vtest build: macos
module main

import html
import stbi
import layout
import painting
import ggshape

fn test_svg_analytic_path_keeps_the_picture_sample_count() {
	old := document_geometry_grid
	defer { document_geometry_grid = old }
	bytes := $embed_file('@VMODROOT/Tests/Browser/Brave/diagnostic/svg-promoted-analytic-edges.png').to_bytes()
	reference := stbi.load_from_memory(bytes.data, bytes.len, desired_channels: 4) or { panic(err) }
	defer { reference.free() }
	// The first dot shares the root's multisampled tile. The next dot belongs
	// to a promoted picture with no tessellated paths and uses one sample.
	for multisampled in [false, true] {
		for origin in [0, 800] {
			for column in [0, 1] {
				document_geometry_grid = DocumentGeometryGrid{
					width:    64
					height:   64
					columns:  2
					rows:     1
					origin_x: origin
					origin_y: origin
					cells:    if multisampled { [i32(column)] } else { []i32{} }
				}
				segment := [f32(6), 0, 0, 8, 8, 0, 0, 0, 0, 0, 0, 0]!
				path := C.VoxGraphitePath{
					matrix:        [f32(1), 0, 2, 0, 1, 2, 0, 0, 1]!
					segments:      unsafe { &segment[0] }
					segment_count: 1
					red:           204
					alpha:         255
					opacity:       1
				}
				pitch := 56
				mut pixels := []u8{len: 12 * pitch, init: 255}
				assert draw_document_path_tiles(pixels.data, 12, 12, i32(pitch), 1,
					origin + column * 62 + 12, origin + 14, &path) == 1
				for y in 0 .. 8 {
					for x in 0 .. 8 {
						i := (y + 2) * pitch + (x + 2) * 4
						j := ((y + 16 + if multisampled { 0 } else { 48 }) * 320 + x + 14) * 4
						for c in 0 .. 4 {
							channel := if c == 0 {
								2
							} else if c == 2 {
								0
							} else {
								c
							}
							assert pixels[i + channel] == unsafe { reference.data[j + c] }, 'samples=${multisampled}, origin=${origin}, column=${column}, x=${x}, y=${y}, channel=${c}'
						}
					}
				}
				for y in 0 .. 12 {
					for x in 48 .. pitch {
						assert pixels[y * pitch + x] == 255
					}
				}
			}
		}
	}
}

fn test_single_tile_leaf_region_excludes_tile_overlap_and_fringe() {
	grid := DocumentGeometryGrid{width: 64, height: 64, columns: 2, rows: 2}
	region := single_tile_leaf_region(grid, 63, 63, 12, 12, 1, 1) or { panic('missing region') }
	assert [region.x, region.y, region.width, region.height] == [1, 1, 12, 12]
	assert single_tile_leaf_region(grid, 62, 63, 12, 12, 0, 1) == none
	assert single_tile_leaf_region(grid, 63, 62, 12, 12, 1, 0) == none
	assert single_tile_leaf_region(grid, -1, 12, 12, 12, 0, 0) == none
	assert single_tile_leaf_region(grid, 120, 120, 8, 8, 1, 1) == none
}

fn test_single_tile_shape_preserves_padded_backdrop_rows() {
	old := document_geometry_grid
	defer { document_geometry_grid = old }
	grid := DocumentGeometryGrid{width: 64, height: 64, columns: 2, rows: 2, cells: [i32(3)]}
	document_geometry_grid = grid
	shape := C.VoxGraphiteShape{
		matrix:     [f32(1), 0, 1.25, 0, 1, 1.5, 0, 0, 1]!
		rect:       [f32(0), 0, 9, 9, 3, 3, 3, 3, 3, 3, 3, 3]!
		fill:       1
		anti_alias: 1
		red:        204
		alpha:      127
	}
	pitch := 56
	mut pixels := []u8{len: 12 * pitch, init: 173}
	mut reference := pixels.clone()
	region := ggshape.SurfaceRegion{surface_width: 64, surface_height: 64, x: 4, y: 6, width: 12, height: 12}
	mut draw := shape
	draw.matrix[2] += 4
	draw.matrix[5] += 6
	draw.force_msaa = 1
	assert ggshape.draw_region(reference.data, i32(pitch), region, 1, &draw) == 1
	assert reference != pixels
	assert draw_document_shape_tiles(pixels.data, 12, 12, i32(pitch), 1, 66, 68, &shape) == 1
	assert pixels == reference
	for y in 0 .. 12 {
		for x in 48 .. pitch {
			assert pixels[y * pitch + x] == 173
		}
	}
}

fn test_filled_oval_does_not_request_an_msaa_pass() {
	path := layout.PaintCommand{
		kind:     'draw_svg_path'
		color:    '#cc0000'
		svg_data: &layout.PaintSVGPathData{
			path_data: [f32(6), 0, 0, 8, 8, 0, 0, 0, 0, 0, 0, 0]
		}
	}
	assert chromium_msaa_triggers([path]).len == 0
	assert chromium_msaa_triggers([layout.PaintCommand{ ...path, stroke_color: 'red', stroke_width: 1 }]).len == 1
	mut multiple := path.svg_data.path_data.clone()
	multiple << path.svg_data.path_data
	assert chromium_msaa_triggers([layout.PaintCommand{ ...path, svg_data: &layout.PaintSVGPathData{ path_data: multiple } }]).len == 1
}

fn test_svg_batch_uses_page_grid_for_sparse_chunks_and_local_grid_for_composited_content() {
	root := chromium_raster_grid([], 1440, 900, 1440, 900, 0, 0, 1)
	local := DocumentGeometryGrid{width: 128, height: 128, columns: 1, rows: 1, origin_x: 680}
	grid := picture_raster_grid(local, root, &layout.ChromiumRasterLayer{})
	assert grid.width == 1472 && grid.height == 256 && grid.columns == 1 && grid.rows == 4
	assert grid.origin_x == 0 && grid.origin_y == 0
	for layer in [
		layout.ChromiumRasterLayer{composited_contents: true},
		layout.ChromiumRasterLayer{scroll_contents: true},
		layout.ChromiumRasterLayer{legacy_raster: true},
	] {
		assert picture_raster_grid(local, root, &layer) == local
	}
	assert picture_raster_grid(local, ChromiumRasterGrid{}, &layout.ChromiumRasterLayer{}) == local
}

fn test_svg_batch_preserves_dashed_curve_samples_on_the_document_tile() {
	old := document_picture_grid
	defer { document_picture_grid = old }
	document_picture_grid = DocumentGeometryGrid{width: 1472, height: 256, columns: 1, rows: 4}
	mut document := html.parse_document('<!doctype html><style>body{margin:0}</style>
		<svg style="position:absolute;left:680.546875px;top:405.625px;width:34px;height:34px" viewBox="0 0 20 20">
		<path d="M2 10C2 0 18 0 18 10L10 18Z" fill="red" stroke="#345"
			stroke-width=".75" stroke-dasharray="2 1"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 1440, 900)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
		.filter(it.kind == 'draw_svg_path')
	assert commands.len == 1
	mut paths := []C.VoxGraphitePath{}
	mut stops := [][]f32{}
	mut colors := PaintColorCache{}
	assert colors.append_chromium_svg_paints(&commands[0], 1, mut paths, mut stops)
	assert paths.len == 2
	parent := [f32(1), 0, -678, 0, 1, -403, 0, 0, 1]!
	viewport := [f32(680), 405, 35, 35]!
	mut pixels := []u8{len: 40 * 40 * 4, init: 255}
	assert draw_document_svg_tiles(pixels.data, 40, 40, 160, 7, 678, 403,
		paths.data, 2, &parent[0], &viewport[0], [][12]f32{}) == 1
	// Chromium's 34px viewBox stroke covers one sample at (701,434).
	// Rendering on the cropped 40px surface instead loses that sample.
	offset := ((434 - 403) * 40 + 701 - 678) * 4
	assert pixels[offset..offset + 4] == [u8(213), 208, 204, 255]
}

fn test_svg_batch_crossing_tile_gutters_blends_each_pixel_once() {
	old := document_picture_grid
	defer { document_picture_grid = old }
	document_picture_grid = DocumentGeometryGrid{
		width: 64
		height: 64
		columns: 2
		rows: 2
		origin_x: 100
		origin_y: 200
	}
	segments := [f32(0), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 12, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 12, 12, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 12, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	parent := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	path := C.VoxGraphitePath{matrix: parent, segments: segments.data, segment_count: 5, alpha: 128}
	viewport := [f32(1), 1, 10, 10]!
	mut pixels := []u8{len: 12 * 56, init: 255}
	assert draw_document_svg_tiles(pixels.data, 12, 12, 56, 7, 157, 257,
		&path, 1, &parent[0], &viewport[0], [][12]f32{}) == 1
	for y in 0 .. 12 {
		for x in 0 .. 14 {
			i := y * 56 + x * 4
			expected := if x in 1 .. 11 && y in 1 .. 11 { u8(127) } else { u8(255) }
			assert pixels[i..i + 4] == [expected, expected, expected, 255]
		}
	}
}

fn test_inline_svg_round_clip_keeps_gradient_coverage_on_document_tile() {
	old := document_picture_grid
	defer { document_picture_grid = old }
	document_picture_grid = DocumentGeometryGrid{width: 1472, height: 256, columns: 1, rows: 4}
	mut document := html.parse_document('<!doctype html><style>body{margin:0}
		div{position:absolute;left:80.546875px;top:530.625px;width:55px;height:55px;
			overflow:hidden;border-radius:50%}svg{display:block}</style>
		<div><svg width="55" height="55" viewBox="0 0 20 20">
		<linearGradient id="g" x1="0%" x2="0%" y1="0%" y2="100%">
			<stop stop-color="#e2b719"/><stop offset="1" stop-color="#d18800"/>
		</linearGradient><path fill="url(#g)" d="M1 1H19V19H1Z"/></svg></div>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 1440, 900)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
		.filter(it.kind == 'draw_svg_path')
	assert commands.len == 1
	assert chromium_svg_fill_run_end(commands, [0], 0) == 1
	clips := chromium_svg_batch_clips(&commands[0]) or { panic('missing clip') }
	assert clips.len == 1
	assert clips[0][4] == 27.5
	mut stops := [][]f32{}
	path := chromium_svg_gradient_path(&commands[0], false, 1, mut stops) or { panic('missing gradient') }
	parent := [f32(1), 0, -81, 0, 1, -531, 0, 0, 1]!
	viewport := [f32(81), 531, 55, 55]!
	mut pixels := []u8{len: 55 * 55 * 4, init: 255}
	assert draw_document_svg_tiles(pixels.data, 55, 55, 220, 7 | ggshape.svg_direct_clip, 81, 531,
		&path, 1, &parent[0], &viewport[0], clips) == 1
	// Chromium's partially covered edge at (92,580), in BGRA order.
	offset := ((580 - 531) * 55 + 92 - 81) * 4
	assert pixels[offset..offset + 4] == [u8(52), 162, 219, 255]
}

fn test_svg_group_resolves_fill_and_stroke_before_rounded_clip() {
	old := document_picture_grid
	defer { document_picture_grid = old }
	document_picture_grid = DocumentGeometryGrid{width: 1472, height: 256, columns: 1, rows: 4}
	// Chromium samples at (739,731) and (711,433). The first detects
	// clipping the paints independently, the second forcing parent MSAA.
	for i, size in [80, 34] {
		y := [656, 406][i]
		mut document := html.parse_document('<!doctype html><style>body{margin:0}
			div{position:absolute;left:680.546875px;top:${y - 1}.625px;width:${size}px;height:${size}px;
				overflow:hidden;border-radius:50%}svg{display:block}</style>
			<div><svg width="${size}" height="${size}" viewBox="0 0 20 20">
			<g opacity=".6"><path fill="#345" stroke="#abc" stroke-width="1.25"
				d="M1 1H19V19H1Z"/></g></svg></div>')
		defer { document.finalize() }
		document.set_font_rendering_policy(.chromium)
		_ = layout.layout_document_typed_in_viewport(document, 1440, 900)
		commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
		mut index := -1
		for j, command in commands {
			if command.kind == 'draw_svg_path' { index = j }
		}
		assert index > 0
		surface := chromium_svg_run_surface(commands, index)
		assert surface == .opacity_group
		clips := chromium_svg_batch_clips(&commands[index]) or { panic('missing clip') }
		assert clips.len == 1
		mut paths := []C.VoxGraphitePath{}
		mut stops := [][]f32{}
		mut colors := PaintColorCache{}
		assert colors.append_chromium_svg_paints(&commands[index], 1, mut paths, mut stops)
		assert paths.len == 2
		parent := [f32(1), 0, -681, 0, 1, f32(-y), 0, 0, 1]!
		viewport := [f32(681), f32(y), f32(size), f32(size)]!
		mut pixels := []u8{len: size * size * 4}
		assert draw_document_svg_pixels(pixels.data, i32(size), i32(size), i32(size * 4), 0,
			681, i32(y), paths.data, 2, &parent[0], &viewport[0], clips.data, 1, i32(surface)) == 1
		offset := if i == 0 { (75 * size + 58) * 4 } else { (27 * size + 30) * 4 }
		// Composite premultiplied RGBA over white at the group's 3/5 opacity.
		expected := if i == 0 { [231, 236, 241] } else { [206, 210, 214] }
		for channel in 0 .. 3 {
			ink := int(pixels[offset + 3]) - int(pixels[offset + channel])
			assert 255 - (ink * 3 + 2) / 5 == expected[channel]
		}
	}
}

fn test_svg_image_clip_keeps_fractional_radii_relative_to_the_fitted_image() {
	paintable := painting.NavigableContainerViewportPaintable{
		viewport_rect: painting.Rect{30, 40, 55, 55}
		nested_rect:   painting.Rect{23, 45, 70, 45}
		border_radii:  painting.BorderRadiiData{
			top_left:     painting.BorderRadiusData{29.5, 28.5}
			bottom_right: painting.BorderRadiusData{13.25, 14.75}
		}
		border_widths: painting.PixelBox{top: 1, left: 2, bottom: 3, right: 4}
	}
	converter := painting.new_device_pixel_converter(1)!
	result := paintable.paint(converter) or { panic('missing image geometry') }
	clip := chromium_svg_image_clip(&paintable, result) or { panic('missing image clip') }
	assert clip == [f32(7), -5, 55, 55, 27.5, 27.5, 0, 0, 9.25, 11.75, 0, 0]!
	assert chromium_svg_image_clip(&painting.NavigableContainerViewportPaintable{}, result) == none
}

fn test_rounded_svg_background_uses_parent_clip_coverage_on_restore() {
	old := document_picture_grid
	defer { document_picture_grid = old }
	document_picture_grid = DocumentGeometryGrid{width: 1472, height: 256, columns: 1, rows: 4}
	mut document := html.parse_document('<!doctype html><style>body{margin:0}svg{display:block}</style><svg width="24" height="24">
		<path d="M1 1H23V23H1Z" fill="#e62f5d" stroke="#129ac2" stroke-width="2.25"
			stroke-linejoin="round"/></svg>')
	defer { document.finalize() }
	document.set_font_rendering_policy(.chromium)
	_ = layout.layout_document_typed_in_viewport(document, 1440, 900)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing SVG') })
		.filter(it.kind == 'draw_svg_path')
	assert commands.len == 1
	mut paths := []C.VoxGraphitePath{}
	mut stops := [][]f32{}
	mut colors := PaintColorCache{}
	assert colors.append_chromium_svg_paints(&commands[0], 1, mut paths, mut stops)
	assert paths.len == 2
	parent := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	r := f32(24) * f32(.26)
	clip := [f32(0), 0, 24, 24, r, r, r, r, r, r, r, r]!
	mut pixels := []u8{len: 24 * 24 * 4, init: 255}
	assert draw_document_svg_pixels(pixels.data, 24, 24, 96, 1, 390, 5, paths.data, 2,
		&parent[0], &clip[0], &clip[0], 1, i32(ChromiumSVGSurface.image)) == 1
	// Chromium over white at (412,26) on a 24px square with 26% corners.
	offset := (21 * 24 + 22) * 4
	assert pixels[offset..offset + 4] == [u8(88), 184, 212, 255]
}
