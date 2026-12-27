module main

import ggshape
import math

// Non-composited opacity groups have no independent grid. Their filter
// input still follows the document's tile rows and scroll position.
fn (app &BrowserApp) try_end_chromium_blur(page_y f32) i32 {
	grid := document_geometry_grid
	if grid.height <= 2 && app.chromium_raster_grids.len > 0 {
		root := app.chromium_raster_grids[0]
		return C.native_try_end_chromium_blur(f64(page_y) - app.scroll_y,
			i32(root.tile_height), i32(root.rows))
	}
	origin := if grid.clips_negative_origin {
		f64(page_y) - app.scroll_y
	} else {
		f64(page_y) + grid.origin_y / C.native_raster_device_pixel_ratio()
	}
	return C.native_try_end_chromium_blur(origin, i32(grid.height), i32(grid.rows))
}

// The tile owns [top, bottom), but reads an extra border texel at each
// internal edge plus the support of all the remaining blur kernels.
struct BlurTileRows {
	top    int
	bottom int
	height int
}

fn blur_tile_rows(row int, first int, last int, first_y int, tile_height int, height int) BlurTileRows {
	origin := row * (tile_height - 2) - first_y
	return BlurTileRows{
		top: if row == first { 0 } else { origin + 1 }
		bottom: if row == last { height } else { origin + tile_height - 1 }
		height: height
	}
}

fn (tile BlurTileRows) input_rows(pad int) (int, int) {
	return math.max(0, tile.top - 1 - pad), math.min(tile.height, tile.bottom + 1 + pad)
}

// Each tile downsamples about the center of the ink in its own input
// footprint. Include the border texels in that footprint, but only resolve
// the rows owned by this tile. The caller discards the image on failure.
@[export: 'vox_document_color_blur']
fn draw_document_color_blur(src &u8, width i32, height i32, pitch i32, dst &u8, sigma f32,
	ink_x i32, ink_y i32, ink_width i32, ink_height i32, first_y i32, tile_height i32, rows i32) i32 {
	if src == unsafe { nil } || dst == unsafe { nil } || width <= 0 || height <= 0
		|| int(width) * height > 1024 * 1024 || pitch < width * 4 || !(sigma >= .03 && sigma <= 64) {
		return 0
	}
	if tile_height <= 2 || rows <= 1 || !ggshape.color_blur_downsamples(sigma) {
		return ggshape.document_color_blur(src, width, height, pitch, dst, sigma, ink_x, ink_y,
			ink_width, ink_height)
	}
	first := geometry_tile_owner(first_y, tile_height, rows)
	last := geometry_tile_owner(int(first_y) + height - 1, tile_height, rows)
	pad := int(math.ceil(f64(3 * sigma)))
	for row in first .. last + 1 {
		tile := blur_tile_rows(row, first, last, first_y, tile_height, height)
		start, end := tile.input_rows(pad)
		ink_top := math.max(start, int(ink_y))
		ink_bottom := math.min(end, int(ink_y) + ink_height)
		source := unsafe { src + start * pitch }
		target := unsafe { dst + tile.top * width * 4 }
		if ggshape.document_color_blur(source, width, i32(end - start), pitch, target, sigma,
			ink_x, i32(ink_top - start), ink_width, i32(ink_bottom - ink_top),
			output_y: i32(tile.top - start)
			output_height: i32(tile.bottom - tile.top)
		) == 0 {
			return 0
		}
	}
	return 1
}
