@[has_globals]
module main

import ggshape
import layout
import math

__global document_svg_grid = DocumentGeometryGrid{}

// Distant chunks can be split by the layerizer's sparsity threshold without
// creating a separate compositor surface. Their SVGs still share the root
// tile origin and full scroll extent, even on a page with no painted backdrop.
fn svg_batch_raster_grid(current DocumentGeometryGrid, root ChromiumRasterGrid,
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

// Mesh vertices round in tile coordinates. Keep the whole SVG batch on the
// owning tile's sample grid, even when only a few pixels are transferred.
fn draw_document_svg_tiles(pixels &u8, width i32, height i32, pitch i32, flags i32,
	first_x int, first_y int, paths &C.VoxGraphitePath, count i32, parent &f32,
	viewport &f32, rounded_clip &f32) i32 {
	grid := document_svg_grid
	x0 := first_x - int(math.round(grid.origin_x))
	y0 := first_y - int(math.round(grid.origin_y))
	if pixels == unsafe { nil } || parent == unsafe { nil } || pitch < width * 4
		|| !geometry_grid_covers_leaf(grid, x0, y0, int(width), int(height)) {
		return 0
	}
	mut matrix := [9]f32{}
	for i in 0 .. 9 { matrix[i] = unsafe { parent[i] } }
	first_col := geometry_tile_owner(x0, grid.width, grid.columns)
	first_row := geometry_tile_owner(y0, grid.height, grid.rows)
	if region := single_tile_leaf_region(grid, x0, y0, int(width), int(height), first_col, first_row) {
		matrix[2] += f32(region.x)
		matrix[5] += f32(region.y)
		return ggshape.draw_svg_image_region(pixels, pitch, region, flags, paths, count,
			&matrix[0], viewport, rounded_clip)
	}
	// Publish only the interior owned by each tile. Keep the original pixels
	// for the untiled fallback if any part of the batch is unsupported.
	mut result := []u8{len: int(height) * int(pitch)}
	unsafe { vmemcpy(result.data, pixels, result.len) }
	for row in first_row .. geometry_tile_owner(y0 + height - 1, grid.height, grid.rows) + 1 {
		oy := row * (grid.height - 2)
		top := math.max(y0, oy + int(row > 0))
		bottom := math.min(y0 + height, oy + grid.height - int(row + 1 < grid.rows))
		matrix[5] = unsafe { parent[5] } + f32(y0 - oy)
		for col in first_col .. geometry_tile_owner(x0 + width - 1, grid.width, grid.columns) + 1 {
			ox := col * (grid.width - 2)
			left := math.max(x0, ox + int(col > 0))
			right := math.min(x0 + width, ox + grid.width - int(col + 1 < grid.columns))
			matrix[2] = unsafe { parent[2] } + f32(x0 - ox)
			region := ggshape.SurfaceRegion{
				surface_width: grid.width
				surface_height: grid.height
				x: left - ox
				y: top - oy
				width: right - left
				height: bottom - top
			}
			rows := unsafe { &result[(top - y0) * int(pitch) + (left - x0) * 4] }
			if ggshape.draw_svg_image_region(rows, pitch, region, flags, paths, count,
				&matrix[0], viewport, rounded_clip) == 0 {
				return 0
			}
		}
	}
	unsafe { vmemcpy(pixels, result.data, result.len) }
	return 1
}
