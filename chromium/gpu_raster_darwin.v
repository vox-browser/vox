@[has_globals]
module main

import cpuraster
import ggshape
import layout
import math
import os
import platform

struct DocumentGeometryGrid {
	width                 int
	height                int
	columns               int
	rows                  int
	origin_x              f64
	origin_y              f64
	cells                 []i32
	clips_negative_origin bool
}

__global document_geometry_grid = DocumentGeometryGrid{}

__global document_picture_grid = DocumentGeometryGrid{}

// Distant chunks can be split by the layerizer's sparsity threshold without
// creating a separate compositor surface. SVG batches and CSS filters still
// share the root tile origin and scroll extent on a page with no backdrop.
fn picture_raster_grid(current DocumentGeometryGrid, root ChromiumRasterGrid,
	layer &layout.ChromiumRasterLayer) DocumentGeometryGrid {
	if layer.composited_contents || layer.scroll_contents || layer.legacy_raster
		|| root.columns <= 0 || root.rows <= 0 {
		return current
	}
	return DocumentGeometryGrid{
		width: root.tile_width
		height: root.tile_height
		columns: root.columns
		rows: root.rows
		clips_negative_origin: true
	}
}

fn set_document_geometry_grid(grid ChromiumRasterGrid, origin_x f64, origin_y f64, content_height f64, scale f64, clips_negative_origin bool) {
	document_geometry_grid = DocumentGeometryGrid{
		width:                 grid.tile_width
		height:                grid.tile_height
		columns:               grid.columns
		rows:                  if grid.tile_height > 2 {
			math.max(1, int(math.ceil((content_height * scale - 2) / (grid.tile_height - 2))))
		} else {
			1
		}
		origin_x:              origin_x * scale
		origin_y:              origin_y * scale
		cells:                 grid.native_cells
		clips_negative_origin: clips_negative_origin
	}
}

fn geometry_tile_owner(coordinate int, size int, count int) int {
	return math.max(0, math.min(count - 1, if coordinate <= size - 2 {
		0
	} else {
		(coordinate - 1) / (size - 2)
	}))
}

// Native leaf readbacks add two pixels around ink. That padding can cross
// the compositor picture's origin; retain its tile and leave the outside
// fringe unchanged rather than changing the GPU raster coordinate space.
fn geometry_grid_covers_leaf(grid DocumentGeometryGrid, x int, y int, width int, height int) bool {
	if grid.width <= 2 || grid.height <= 2 || grid.columns <= 0 || grid.rows <= 0
		|| grid.width * grid.height > 8 * 1024 * 1024 || width <= 0 || height <= 0 {
		return false
	}
	right := grid.columns * (grid.width - 2) + 2
	bottom := grid.rows * (grid.height - 2) + 2
	return x >= -2 && y >= -2 && x < right && y < bottom && x + width > 0 && y + height > 0
		&& x + width <= right + 2 && y + height <= bottom + 2
}

fn geometry_grid_intersects_leaf(grid DocumentGeometryGrid, x int, y int, width int, height int) bool {
	if grid.width <= 2 || grid.height <= 2 || grid.columns <= 0 || grid.rows <= 0
		|| width <= 0 || height <= 0 {
		return false
	}
	right := grid.columns * (grid.width - 2) + 2
	bottom := grid.rows * (grid.height - 2) + 2
	left, top := math.max(x, 0), math.max(y, 0)
	return geometry_grid_covers_leaf(grid, left, top, math.min(x + width, right) - left,
		math.min(y + height, bottom) - top)
}

fn geometry_grid_covers_filter_output(grid DocumentGeometryGrid, x int, y int, clip [4]f32) bool {
	if grid.width <= 2 || grid.height <= 2 || grid.columns <= 0 || grid.rows <= 0 { return false }
	for value in clip {
		if math.is_nan(value) || math.is_inf(value, 0) { return false }
	}
	right := grid.columns * (grid.width - 2) + 2
	bottom := grid.rows * (grid.height - 2) + 2
	if clip[2] <= clip[0] || clip[3] <= clip[1]
		|| clip[2] + f32(x) > right || clip[3] + f32(y) > bottom {
		return false
	}
	// The root picture clips negative document coordinates before publication.
	// Offscreen readbacks can include that invisible fringe in their own clip.
	if grid.clips_negative_origin {
		return clip[2] + f32(x) > 0 && clip[3] + f32(y) > 0
	}
	return clip[0] + f32(x) >= 0 && clip[1] + f32(y) >= 0
}

// VOX_GG_FULL_TILE_TRANSFERS=1 restores whole-tile uploads and readbacks for
// every leaf, for matched comparisons.
const full_tile_leaf_transfers = os.getenv('VOX_GG_FULL_TILE_TRANSFERS') != ''
const retain_full_rectangular_shadow_tiles = os.getenv('VOX_FULL_RECTANGULAR_SHADOW_TILES') != ''
const rectangular_shadow_tile_diagnostics = os.getenv('VOX_RECTANGULAR_SHADOW_TILE_DIAGNOSTICS') != ''
const retain_single_tile_leaf_copies = os.getenv('VOX_RETAIN_SINGLE_TILE_LEAF_COPIES') == '1'
const document_geometry_diagnostics = os.getenv('VOX_GG_DIAGNOSTICS') == '1'

// When one tile publishes every pixel, the leaf's own buffer can receive the
// readback. Keep the tile coordinates and exclude padding owned by another tile.
fn single_tile_leaf_region(grid DocumentGeometryGrid, x int, y int, width int, height int,
	col int, row int) ?ggshape.SurfaceRegion {
	local_x := x - col * (grid.width - 2)
	local_y := y - row * (grid.height - 2)
	if local_x < int(col > 0) || local_y < int(row > 0)
		|| local_x + width > grid.width - int(col + 1 < grid.columns)
		|| local_y + height > grid.height - int(row + 1 < grid.rows) {
		return none
	}
	return ggshape.SurfaceRegion{
		surface_width: grid.width
		surface_height: grid.height
		x: local_x
		y: local_y
		width: width
		height: height
	}
}

// A leaf is drawn on a surface of its compositor tile's size, which keeps the
// tile's sample positions, but it can change only its own rows. LeafTileRows
// holds the leaf's part of one tile: the backdrop to upload and, after the
// draw, the pixels to publish. A tile is megabytes; a typical leaf is a few
// kilobytes.
struct LeafTileRows {
	region ggshape.SurfaceRegion
	pitch  int
	pixels []u8
}

// The rows of `pixels` (a leaf at x0, y0) inside the tile at ox, oy. Returns
// none when the leaf's whole-tile path has to handle this tile.
fn leaf_tile_rows(grid DocumentGeometryGrid, pixels &u8, pitch int, backdrop i32, x0 int, y0 int,
	ox int, oy int, left int, top int, right int, bottom int) ?LeafTileRows {
	if full_tile_leaf_transfers || right <= left || bottom <= top { return none }
	row_bytes := (right - left) * 4
	mut storage := []u8{len: row_bytes * (bottom - top)}
	if backdrop != 0 {
		for y in top .. bottom {
			unsafe {
				vmemcpy(&storage[(y - top) * row_bytes],
					pixels + (y - y0) * pitch + (left - x0) * 4, row_bytes)
			}
		}
	}
	return LeafTileRows{
		region: ggshape.SurfaceRegion{
			surface_width:  grid.width
			surface_height: grid.height
			x:              left - ox
			y:              top - oy
			width:          right - left
			height:         bottom - top
		}
		pitch:  row_bytes
		pixels: storage
	}
}

// Copy the published part of a drawn leaf region into the leaf's result.
fn (rows &LeafTileRows) publish(mut result []u8, pitch int, x0 int, y0 int, left int, top int,
	publish_left int, publish_top int, publish_right int, publish_bottom int) {
	if publish_right <= publish_left { return }
	source := unsafe { &u8(rows.pixels.data) }
	for y in publish_top .. publish_bottom {
		unsafe {
			vmemcpy(&result[(y - y0) * pitch + (publish_left - x0) * 4],
				source + (y - top) * rows.pitch + (publish_left - left) * 4,
				(publish_right - publish_left) * 4)
		}
	}
}

fn document_shape_uses_tiles(grid DocumentGeometryGrid, x int, y int, width int, height int,
	shape &C.VoxGraphiteShape) bool {
	return geometry_grid_covers_leaf(grid, x, y, width, height)
		|| (shape.has_filter_clip != 0 && ggshape.rotated_filter_supported(shape)
			&& geometry_grid_covers_filter_output(grid, x, y, shape.filter_clip)
			&& geometry_grid_intersects_leaf(grid, x, y, width, height))
}

fn document_shape_in_tile(shape &C.VoxGraphiteShape, grid DocumentGeometryGrid, x0 int, y0 int,
	col int, row int) C.VoxGraphiteShape {
	ox, oy := col * (grid.width - 2), row * (grid.height - 2)
	mut draw := *shape
	draw.matrix[2] += f32(x0 - ox)
	draw.matrix[5] += f32(y0 - oy)
	if draw.has_filter_clip != 0 {
		draw.filter_clip[0] += f32(x0 - ox)
		draw.filter_clip[2] += f32(x0 - ox)
		draw.filter_clip[1] += f32(y0 - oy)
		draw.filter_clip[3] += f32(y0 - oy)
	}
	if grid.origin_x != 0 || grid.origin_y != 0 {
		draw = ggshape.localize_rounded_shape(draw, -(draw.matrix[2] + f32(ox)) / draw.matrix[0],
			-(draw.matrix[5] + f32(oy)) / draw.matrix[4])
	}
	draw.force_msaa = i32(i32(row * grid.columns + col) in grid.cells)
	return draw
}

fn draw_document_shape_tiles(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	first_x int, first_y int, shape &C.VoxGraphiteShape) i32 {
	grid := document_geometry_grid
	if document_geometry_diagnostics {
		eprintln('VOX_GEOMETRY target=${width}x${height} first=${first_x},${first_y} grid=${grid.width}x${grid.height}/${grid.columns},${grid.rows} origin=${grid.origin_x},${grid.origin_y} filter_clip=${shape.has_filter_clip}:${shape.filter_clip}')
	}
	x0 := first_x - int(math.round(grid.origin_x))
	y0 := first_y - int(math.round(grid.origin_y))
	if !document_shape_uses_tiles(grid, x0, y0, int(width), int(height), shape) {
		return ggshape.draw(pixels, width, height, pitch, backdrop, shape)
	}
	first_col := geometry_tile_owner(x0, grid.width, grid.columns)
	first_row := geometry_tile_owner(y0, grid.height, grid.rows)
	if !retain_single_tile_leaf_copies && !full_tile_leaf_transfers && shape.has_filter_clip == 0 {
		if region := single_tile_leaf_region(grid, x0, y0, int(width), int(height), first_col, first_row) {
			draw := document_shape_in_tile(shape, grid, x0, y0, first_col, first_row)
			if ggshape.draw_region(pixels, pitch, region, backdrop, &draw) != 0 {
				if document_geometry_diagnostics {
					eprintln('VOX_GEOMETRY direct leaf rows shape ${width}x${height}')
				}
				return 1
			}
		}
	}
	mut result := []u8{len: int(height) * int(pitch)}
	unsafe { vmemcpy(result.data, pixels, result.len) }
	// Allocated by the first tile that needs whole-tile transfers.
	mut tile := []u8{}
	for row in first_row .. geometry_tile_owner(y0 + height - 1, grid.height, grid.rows) + 1 {
		oy := row * (grid.height - 2)
		for col in first_col .. geometry_tile_owner(x0 + width - 1, grid.width, grid.columns) + 1 {
			ox := col * (grid.width - 2)
			left, top := math.max(x0, ox), math.max(y0, oy)
			right, bottom := math.min(x0 + width, ox + grid.width), math.min(y0 + height, oy + grid.height)
			draw := document_shape_in_tile(shape, grid, x0, y0, col, row)
			publish_left := math.max(x0, ox + if col > 0 { 1 } else { 0 })
			publish_top := math.max(y0, oy + if row > 0 { 1 } else { 0 })
			publish_right := math.min(x0 + width, ox + grid.width - if col + 1 < grid.columns {
				1
			} else {
				0
			})
			publish_bottom := math.min(y0 + height, oy + grid.height - if row + 1 < grid.rows {
				1
			} else {
				0
			})
			// The analytic rectangular blur only blends with the backdrop
			// under each output pixel, even with filter clip metadata.
			bounded_shadow := draw.has_filter_clip != 0 && !retain_full_rectangular_shadow_tiles
				&& !retain_whole_tile_shape_draws
				&& (right - left < grid.width || bottom - top < grid.height)
				&& ggshape.rectangular_shadow_supported(&draw)
			if draw.has_filter_clip == 0 || bounded_shadow {
				if rows := leaf_tile_rows(grid, pixels, int(pitch), backdrop, x0, y0, ox, oy,
					left, top, right, bottom) {
					if ggshape.draw_region(rows.pixels.data, i32(rows.pitch), rows.region, backdrop, &draw) != 0 {
						if bounded_shadow && rectangular_shadow_tile_diagnostics {
							eprintln('VOX_RECTANGULAR_SHADOW_TILE full=${grid.width}x${grid.height} rows=${rows.region.width}x${rows.region.height}')
						}
						rows.publish(mut result, int(pitch), x0, y0, left, top, publish_left,
							publish_top, publish_right, publish_bottom)
						continue
					}
				}
			}
			if !retain_whole_tile_shape_draws {
				// The tile holds only the leaf's rows; draw it through the leaf
				// raster cache, which keeps that rectangle of the result.
				leaf_width := right - left
				mut leaf_rows := []u8{len: leaf_width * (bottom - top) * 4}
				for y in top .. bottom {
					unsafe {
						vmemcpy(&leaf_rows[(y - top) * leaf_width * 4],
							pixels + (y - y0) * int(pitch) + (left - x0) * 4, leaf_width * 4)
					}
				}
				if ggshape.draw_tile_leaf(mut leaf_rows, left - ox, top - oy, leaf_width, bottom - top,
					grid.width, grid.height, backdrop, &draw) == 0 {
					return 0
				}
				for y in publish_top .. publish_bottom {
					unsafe {
						vmemcpy(&result[(y - y0) * int(pitch) + (publish_left - x0) * 4],
							&leaf_rows[((y - top) * leaf_width + publish_left - left) * 4],
							(publish_right - publish_left) * 4)
					}
				}
				continue
			}
			if tile.len == 0 { tile = []u8{len: grid.width * grid.height * 4} }
			for i in 0 .. tile.len { tile[i] = 0 }
			for y in top .. bottom {
				unsafe {
					vmemcpy(&tile[((y - oy) * grid.width + left - ox) * 4],
						pixels + (y - y0) * int(pitch) + (left - x0) * 4, (right - left) * 4)
				}
			}
			if ggshape.draw(tile.data, i32(grid.width), i32(grid.height), i32(grid.width * 4), backdrop, &draw) == 0 {
				return 0
			}
			for y in publish_top .. publish_bottom {
				unsafe {
					vmemcpy(&result[(y - y0) * int(pitch) + (publish_left - x0) * 4],
						&tile[((y - oy) * grid.width + publish_left - ox) * 4], (publish_right - publish_left) * 4)
				}
			}
		}
	}
	unsafe { vmemcpy(pixels, result.data, result.len) }
	return 1
}

// The cropped buffer holds only pixels covered by the Quartz repaint clip.
// Pick the same surface and tile grid as the full leaf, then transfer only the
// output pixels owned by each intersecting tile.
fn draw_document_shape_region(pixels &u8, pitch i32, backdrop i32, first_x int, first_y int,
	region ggshape.SurfaceRegion, shape &C.VoxGraphiteShape) i32 {
	grid := document_geometry_grid
	x0 := first_x - int(math.round(grid.origin_x))
	y0 := first_y - int(math.round(grid.origin_y))
	if !document_shape_uses_tiles(grid, x0, y0, region.surface_width, region.surface_height, shape) {
		return ggshape.draw_region(pixels, pitch, region, backdrop, shape)
	}
	left, top := x0 + region.x, y0 + region.y
	right, bottom := left + region.width, top + region.height
	for row in geometry_tile_owner(top, grid.height, grid.rows) .. geometry_tile_owner(bottom - 1, grid.height, grid.rows) + 1 {
		oy := row * (grid.height - 2)
		y := math.max(top, oy + int(row > 0))
		y_end := math.min(bottom, oy + grid.height - int(row + 1 < grid.rows))
		for col in geometry_tile_owner(left, grid.width, grid.columns) .. geometry_tile_owner(right - 1, grid.width, grid.columns) + 1 {
			ox := col * (grid.width - 2)
			x := math.max(left, ox + int(col > 0))
			x_end := math.min(right, ox + grid.width - int(col + 1 < grid.columns))
			if x_end <= x || y_end <= y { continue }
			draw := document_shape_in_tile(shape, grid, x0, y0, col, row)
			rows := unsafe { pixels + (y - top) * int(pitch) + (x - left) * 4 }
			if ggshape.draw_region(rows, pitch, ggshape.SurfaceRegion{
				surface_width: grid.width
				surface_height: grid.height
				x: x - ox
				y: y - oy
				width: x_end - x
				height: y_end - y
			}, backdrop, &draw) == 0 {
				return 0
			}
		}
	}
	return 1
}

// Same-binary control: draw a whole-tile shape leaf (a filtered shape, or one
// whose region rows are unavailable) on a full tile copy every time.
const retain_whole_tile_shape_draws = os.getenv('VOX_RETAIN_WHOLE_TILE_SHAPE_DRAWS') != ''

// Replay SVG leaves in the owning picture tile, including its sample count.
fn draw_document_path_tiles(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	first_x int, first_y int, path &C.VoxGraphitePath) i32 {
	if pixels == unsafe { nil } || path == unsafe { nil }
		|| width <= 0 || height <= 0 || pitch < width * 4 {
		return 0
	}
	grid := document_geometry_grid
	x0 := first_x - int(math.round(grid.origin_x))
	y0 := first_y - int(math.round(grid.origin_y))
	if !geometry_grid_covers_leaf(grid, x0, y0, int(width), int(height)) {
		return ggshape.draw_path(pixels, width, height, pitch, backdrop, path)
	}
	first_col := geometry_tile_owner(x0, grid.width, grid.columns)
	first_row := geometry_tile_owner(y0, grid.height, grid.rows)
	if !retain_single_tile_leaf_copies && !full_tile_leaf_transfers {
		if region := single_tile_leaf_region(grid, x0, y0, int(width), int(height), first_col, first_row) {
			mut draw := *path
			draw.matrix[2] += f32(region.x)
			draw.matrix[5] += f32(region.y)
			multisampled := i32(first_row * grid.columns + first_col) in grid.cells
			if ggshape.draw_path_region(pixels, pitch, region, backdrop, &draw, multisampled) != 0 {
				if document_geometry_diagnostics {
					eprintln('VOX_GEOMETRY direct leaf rows path ${width}x${height}')
				}
				return 1
			}
		}
	}
	mut result := []u8{len: int(height) * int(pitch)}
	unsafe { vmemcpy(result.data, pixels, result.len) }
	// Allocated by the first tile that needs whole-tile transfers.
	mut tile := []u8{}
	for row in first_row .. geometry_tile_owner(y0 + height - 1, grid.height, grid.rows) + 1 {
		oy := row * (grid.height - 2)
		for col in first_col .. geometry_tile_owner(x0 + width - 1, grid.width, grid.columns) + 1 {
			ox := col * (grid.width - 2)
			left, top := math.max(x0, ox), math.max(y0, oy)
			right, bottom := math.min(x0 + width, ox + grid.width), math.min(y0 + height, oy + grid.height)
			mut draw := *path
			draw.matrix[2] += f32(x0 - ox)
			draw.matrix[5] += f32(y0 - oy)
			multisampled := i32(row * grid.columns + col) in grid.cells
			publish_left := math.max(x0, ox + if col > 0 { 1 } else { 0 })
			publish_top := math.max(y0, oy + if row > 0 { 1 } else { 0 })
			publish_right := math.min(x0 + width, ox + grid.width - if col + 1 < grid.columns {
				1
			} else {
				0
			})
			publish_bottom := math.min(y0 + height, oy + grid.height - if row + 1 < grid.rows {
				1
			} else {
				0
			})
			if rows := leaf_tile_rows(grid, pixels, int(pitch), backdrop, x0, y0, ox, oy,
				left, top, right, bottom) {
				if ggshape.draw_path_region(rows.pixels.data, i32(rows.pitch), rows.region, backdrop, &draw, multisampled) != 0 {
					rows.publish(mut result, int(pitch), x0, y0, left, top, publish_left,
						publish_top, publish_right, publish_bottom)
					continue
				}
			}
			if tile.len == 0 { tile = []u8{len: grid.width * grid.height * 4} }
			for i in 0 .. tile.len { tile[i] = 0 }
			for y in top .. bottom {
				unsafe {
					vmemcpy(&tile[((y - oy) * grid.width + left - ox) * 4],
						pixels + (y - y0) * int(pitch) + (left - x0) * 4, (right - left) * 4)
				}
			}
			result_code := if multisampled {
				ggshape.draw_multisampled_path(tile.data, i32(grid.width), i32(grid.height), i32(grid.width * 4), backdrop, &draw)
			} else {
				ggshape.draw_path(tile.data, i32(grid.width), i32(grid.height), i32(grid.width * 4), backdrop, &draw)
			}
			if result_code == 0 { return 0 }
			for y in publish_top .. publish_bottom {
				unsafe {
					vmemcpy(&result[(y - y0) * int(pitch) + (publish_left - x0) * 4],
						&tile[((y - oy) * grid.width + publish_left - ox) * 4], (publish_right - publish_left) * 4)
				}
			}
		}
	}
	unsafe { vmemcpy(pixels, result.data, result.len) }
	return 1
}

fn draw_document_shape_group_tiles(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	first_x int, first_y int, shapes &C.VoxGraphiteShape, count i32) i32 {
	return draw_document_shape_glyph_tiles(pixels, width, height, pitch, backdrop, first_x, first_y, shapes, count, [])
}

fn draw_document_shape_glyph_tiles(pixels &u8, width i32, height i32, pitch i32, backdrop i32, first_x int, first_y int, shapes &C.VoxGraphiteShape, count i32, glyphs []ggshape.GlyphCoverage) i32 {
	if width <= 0 || height <= 0 || pitch < width * 4 || glyphs.len > 16 { return 0 }
	for glyph in glyphs { if glyph.pixels.len != int(width) * int(height) { return 0 } }
	grid := document_geometry_grid
	x0 := first_x - int(math.round(grid.origin_x))
	y0 := first_y - int(math.round(grid.origin_y))
	mut clipped_filter := false
	for i in 0 .. int(count) {
		shape := unsafe { &shapes[i] }
		clipped_filter = clipped_filter || (shape.has_filter_clip != 0 && ggshape.rotated_filter_supported(shape)
			&& geometry_grid_covers_filter_output(grid, x0, y0, shape.filter_clip))
	}
	if !geometry_grid_covers_leaf(grid, x0, y0, int(width), int(height))
		&& !(clipped_filter && geometry_grid_intersects_leaf(grid, x0, y0, int(width), int(height))) {
		return ggshape.draw_shapes_with_glyphs(pixels, width, height, pitch, backdrop, shapes, count, glyphs)
	}
	mut result := []u8{len: int(height) * int(pitch)}
	unsafe { vmemcpy(result.data, pixels, result.len) }
	// Allocated by the first tile that needs whole-tile transfers.
	mut tile := []u8{}
	for row in geometry_tile_owner(y0, grid.height, grid.rows) .. geometry_tile_owner(y0 + height - 1, grid.height, grid.rows) + 1 {
		oy := row * (grid.height - 2)
		for col in geometry_tile_owner(x0, grid.width, grid.columns) .. geometry_tile_owner(x0 + width - 1, grid.width, grid.columns) + 1 {
			ox := col * (grid.width - 2)
			left, top := math.max(x0, ox), math.max(y0, oy)
			right, bottom := math.min(x0 + width, ox + grid.width), math.min(y0 + height, oy + grid.height)
			mut draws := []C.VoxGraphiteShape{cap: int(count)}
			mut filtered := false
			for i in 0 .. int(count) {
				mut draw := unsafe { shapes[i] }
				draw.matrix[2] += f32(x0 - ox)
				draw.matrix[5] += f32(y0 - oy)
				if draw.has_filter_clip != 0 {
					filtered = true
					draw.filter_clip[0] += f32(x0 - ox)
					draw.filter_clip[2] += f32(x0 - ox)
					draw.filter_clip[1] += f32(y0 - oy)
					draw.filter_clip[3] += f32(y0 - oy)
				}
				draw.force_msaa = i32(i32(row * grid.columns + col) in grid.cells)
				draws << draw
			}
			// Glyph coverage is a whole-tile mask, and a filter layer reads the
			// pixels around its output; both keep whole-tile transfers.
			if glyphs.len == 0 && !filtered {
				if rows := leaf_tile_rows(grid, pixels, int(pitch), backdrop, x0, y0, ox, oy,
					left, top, right, bottom) {
					if ggshape.draw_shapes_region(rows.pixels.data, i32(rows.pitch), rows.region, backdrop,
						draws.data, count) != 0 {
						rows.publish(mut result, int(pitch), x0, y0, left, top,
							math.max(x0, ox + if col > 0 { 1 } else { 0 }),
							math.max(y0, oy + if row > 0 { 1 } else { 0 }),
							math.min(x0 + width, ox + grid.width - if col + 1 < grid.columns { 1 } else { 0 }),
							math.min(y0 + height, oy + grid.height - if row + 1 < grid.rows { 1 } else { 0 }))
						continue
					}
				}
			}
			if tile.len == 0 { tile = []u8{len: grid.width * grid.height * 4} }
			for i in 0 .. tile.len { tile[i] = 0 }
			for y in top .. bottom {
				unsafe {
					vmemcpy(&tile[((y - oy) * grid.width + left - ox) * 4],
						pixels + (y - y0) * int(pitch) + (left - x0) * 4, (right - left) * 4)
				}
			}
			mut masks := []ggshape.GlyphCoverage{}
			for glyph in glyphs {
				mut mask := []u8{len: grid.width * grid.height}
				for y in top .. bottom {
					for x in left .. right {
						mask[(y - oy) * grid.width + x - ox] = glyph.pixels[(y - y0) * int(width) + x - x0]
					}
				}
				masks << ggshape.GlyphCoverage{ pixels: mask, color: glyph.color }
			}
			if ggshape.draw_shapes_with_glyphs(tile.data, i32(grid.width), i32(grid.height), i32(grid.width * 4), backdrop, draws.data, count, masks) == 0 {
				return 0
			}

			publish_left := math.max(x0, ox + if col > 0 { 1 } else { 0 })
			publish_top := math.max(y0, oy + if row > 0 { 1 } else { 0 })
			publish_right := math.min(x0 + width, ox + grid.width - if col + 1 < grid.columns {
				1
			} else {
				0
			})
			publish_bottom := math.min(y0 + height, oy + grid.height - if row + 1 < grid.rows {
				1
			} else {
				0
			})
			for y in publish_top .. publish_bottom {
				unsafe {
					vmemcpy(&result[(y - y0) * int(pitch) + (publish_left - x0) * 4],
						&tile[((y - oy) * grid.width + publish_left - ox) * 4], (publish_right - publish_left) * 4)
				}
			}
		}
	}
	unsafe { vmemcpy(pixels, result.data, result.len) }
	return 1
}

// Quartz uses RGBA, while gg.canvas's GPU surface transports BGRA.
fn swap_document_raster_channels(pixels &u8, width i32, height i32, pitch i32) {
	unsafe { cpuraster.swap_rgba_red_blue(pixels, width, height, pitch) }
}

@[export: 'vox_draw_document_shape_pixels']
fn draw_document_shape_pixels(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	first_x i32, first_y i32, shape &C.VoxGraphiteShape) i32 {
	// Deferred pictures and chrome can call outside the frame replay arena.
	// All raster work is synchronous; only the caller-owned pixels survive.
	work := platform.begin_thread_scratch('native raster callback')
	defer { work.finish() }
	swap_document_raster_channels(pixels, width, height, pitch)
	draw := document_p3_shape(*shape)
	if draw_bounded_compositor_phase_shape(pixels, width, height, pitch, first_x, first_y, &draw) {
		swap_document_raster_channels(pixels, width, height, pitch)
		return 1
	}
	result := draw_document_shape_tiles(pixels, width, height, pitch, backdrop, first_x, first_y, &draw)
	swap_document_raster_channels(pixels, width, height, pitch)
	return result
}

@[export: 'vox_draw_document_shape_region_pixels']
fn draw_document_shape_region_pixels(pixels &u8, width i32, height i32, backdrop i32,
	first_x i32, first_y i32, surface_width i32, surface_height i32, x i32, y i32,
	shape &C.VoxGraphiteShape) i32 {
	if full_tile_leaf_transfers || retain_whole_tile_shape_draws
		|| compositor_raster_phase != [f64(0), 0]! {
		return 0
	}
	work := platform.begin_thread_scratch('native raster callback')
	defer { work.finish() }
	pitch := width * 4
	swap_document_raster_channels(pixels, width, height, pitch)
	draw := document_p3_shape(*shape)
	result := draw_document_shape_region(pixels, pitch, backdrop, int(first_x), int(first_y),
		ggshape.SurfaceRegion{
			surface_width: int(surface_width)
			surface_height: int(surface_height)
			x: int(x)
			y: int(y)
			width: int(width)
			height: int(height)
		}, &draw)
	swap_document_raster_channels(pixels, width, height, pitch)
	return result
}

@[export: 'vox_draw_document_tiled_path_pixels']
fn draw_document_tiled_path_pixels(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	first_x i32, first_y i32, path &C.VoxGraphitePath) i32 {
	// Deferred pictures and chrome can call outside the frame replay arena.
	// All raster work is synchronous; only the caller-owned pixels survive.
	work := platform.begin_thread_scratch('native raster callback')
	defer { work.finish() }
	swap_document_raster_channels(pixels, width, height, pitch)
	draw := if document_paths_use_p3(path, 1) != 0 { document_p3_path(*path) } else { *path }
	if draw_compositor_phase_path(pixels, width, height, pitch, &draw) {
		swap_document_raster_channels(pixels, width, height, pitch)
		return 1
	}
	result := draw_document_path_tiles(pixels, width, height, pitch, backdrop, first_x, first_y, &draw)
	swap_document_raster_channels(pixels, width, height, pitch)
	return result
}

@[export: 'vox_draw_document_path_pixels']
fn draw_document_path_pixels(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	path &C.VoxGraphitePath) i32 {
	// Deferred pictures and chrome can call outside the frame replay arena.
	// All raster work is synchronous; only the caller-owned pixels survive.
	work := platform.begin_thread_scratch('native raster callback')
	defer { work.finish() }
	// GG reads the incoming pixels only when it draws over a backdrop.
	if backdrop != 0 {
		swap_document_raster_channels(pixels, width, height, pitch)
	}
	draw := if document_paths_use_p3(path, 1) != 0 { document_p3_path(*path) } else { *path }
	result := ggshape.draw_path(pixels, width, height, pitch, backdrop, &draw)
	swap_document_raster_channels(pixels, width, height, pitch)
	return result
}

// Adjacent SVG paints keep their samples until the shared resolve. The native
// boundary supplies only destination pixels and retained descriptors.
@[export: 'vox_draw_document_svg_pixels']
fn draw_document_svg_pixels(pixels &u8, width i32, height i32, pitch i32, backdrop i32,
	first_x i32, first_y i32, paths &C.VoxGraphitePath, count i32, parent &f32, viewport &f32,
	rounded_clip &f32, clip_count i32, surface i32) i32 {
	if clip_count < 0 || clip_count > 65536
		|| (clip_count > 0 && rounded_clip == unsafe { nil }) { return 0 }
	// Deferred pictures and chrome can call outside the frame replay arena.
	// All raster work is synchronous; only the caller-owned pixels survive.
	work := platform.begin_thread_scratch('native raster callback')
	defer { work.finish() }
	swap_document_raster_channels(pixels, width, height, pitch)
	mut converted := []C.VoxGraphitePath{}
	if document_paths_use_p3(paths, count) != 0 {
		for i in 0 .. int(count) { converted << document_p3_path(unsafe { paths[i] }) }
	}
	draws := if converted.len > 0 { converted.data } else { paths }
	// Opacity groups and rounded background pictures choose their sample
	// count inside the layer. Forcing parent MSAA changes the clip on restore.
	flags := if surface == i32(ChromiumSVGSurface.opacity_group) {
		i32(ggshape.svg_hard_viewport | ggshape.svg_isolated)
	} else if surface == i32(ChromiumSVGSurface.image) && clip_count > 0 {
		i32(ggshape.svg_hard_viewport)
	} else if surface == i32(ChromiumSVGSurface.inline_path) && clip_count > 0 {
		i32(ggshape.svg_force_msaa | ggshape.svg_hard_viewport | ggshape.svg_direct_clip)
	} else {
		i32(ggshape.svg_force_msaa | ggshape.svg_hard_viewport)
	}
	clips := [][12]f32{len: int(clip_count)}
	if clip_count > 0 {
		unsafe { vmemcpy(clips.data, rounded_clip, clips.len * int(sizeof([12]f32))) }
	}
	if draw_compositor_phase_svg(pixels, width, height, pitch, draws, count, parent, viewport,
		clips, flags) {
		swap_document_raster_channels(pixels, width, height, pitch)
		return 1
	}
	draw_flags := if backdrop != 0 { flags | i32(ggshape.svg_backdrop) } else { flags }
	mut result := draw_document_svg_tiles(pixels, width, height, pitch, draw_flags, first_x, first_y,
		draws, count, parent, viewport, clips)
	if result == 0 {
		result = ggshape.draw_svg_image(pixels, width, height, pitch, draw_flags, draws, count, parent,
			viewport, clips)
	}
	swap_document_raster_channels(pixels, width, height, pitch)
	return result
}

@[export: 'vox_draw_document_shape_group_pixels']
fn draw_document_shape_group_pixels(pixels &u8, width i32, height i32, pitch i32, backdrop i32, first_x i32, first_y i32, shapes &C.VoxGraphiteShape, count i32) i32 {
	// Deferred pictures and chrome can call outside the frame replay arena.
	// All raster work is synchronous; only the caller-owned pixels survive.
	work := platform.begin_thread_scratch('native raster callback')
	defer { work.finish() }
	swap_document_raster_channels(pixels, width, height, pitch)
	mut converted := []C.VoxGraphiteShape{}
	if C.native_document_raster_uses_p3() != 0 {
		for i in 0 .. int(count) { converted << document_p3_shape(unsafe { shapes[i] }) }
	}
	draws := if converted.len > 0 { converted.data } else { shapes }
	result := draw_document_shape_group_tiles(pixels, width, height, pitch, backdrop, first_x, first_y, draws, count)
	swap_document_raster_channels(pixels, width, height, pitch)
	return result
}
