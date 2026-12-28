module main

import ggshape
import math

// Sparse chunks in a single picture share a sampling grid. An opacity
// group without a selected picture still follows the root scroll position.
fn (app &BrowserApp) try_end_chromium_blur(page_x f32, page_y f32) i32 {
	grid := document_picture_grid
	if grid.height <= 2 && app.chromium_raster_grids.len > 0 {
		root := app.chromium_raster_grids[0]
		return C.native_try_end_chromium_blur(page_x, f64(page_y) - app.scroll_y,
			i32(root.tile_width), i32(root.tile_height), i32(root.columns), i32(root.rows))
	}
	scale := C.native_raster_device_pixel_ratio()
	x := if grid.clips_negative_origin { f64(page_x) } else { f64(page_x) + grid.origin_x / scale }
	y := if grid.clips_negative_origin { f64(page_y) - app.scroll_y } else { f64(page_y) + grid.origin_y / scale }
	return C.native_try_end_chromium_blur(x, y, i32(grid.width), i32(grid.height),
		i32(grid.columns), i32(grid.rows))
}

// Along either axis a tile owns [first, last), but reads its border texels
// and the support of the remaining kernels. The end tiles publish all the
// padded pixels, even when the canvas will eventually clip that padding.
struct BlurTileSpan {
	first int
	last  int
	size  int
	low   int
	high  int
}

fn blur_tile_span(index int, first int, last int, offset int, step int, size int) BlurTileSpan {
	if step <= 2 {
		return BlurTileSpan{0, size, size, 0, size}
	}
	origin := index * (step - 2) - offset
	return BlurTileSpan{
		first: if index == first { 0 } else { origin + 1 }
		last: if index == last { size } else { origin + step - 1 }
		size: size
		low: origin
		high: origin + step
	}
}

fn (span BlurTileSpan) work_range(pad int) (int, int) {
	return math.max(0, span.first - 1 - pad), math.min(span.size, span.last + 1 + pad)
}

// Each tile downsamples about the center of the ink in its own input
// footprint. Include the border texels in that footprint, but only resolve
// the rows owned by this tile. The caller discards the image on failure.
@[export: 'vox_document_color_blur']
fn draw_document_color_blur(src &u8, width i32, height i32, pitch i32, dst &u8, sigma f32,
	ink_x i32, ink_y i32, ink_width i32, ink_height i32, first_y i32, tile_height i32, rows i32, backdrop &u8,
	colors &C.NativeCSSFilterOperation, color_count i32) i32 {
	if src == unsafe { nil } || dst == unsafe { nil } || width <= 0 || height <= 0
		|| int(width) * height > 1024 * 1024 || pitch < width * 4 || !(sigma >= .03 && sigma <= 64) {
		return 0
	}
	matrices := blur_color_matrices(colors, color_count) or { return 0 }
	if tile_height <= 2 || rows <= 1 || !ggshape.color_blur_downsamples(sigma) {
		return ggshape.document_color_blur(src, width, height, pitch, dst, sigma, ink_x, ink_y,
			ink_width, ink_height,
			backdrop: backdrop
			backdrop_pitch: width * 4
			matrices: matrices
		)
	}
	first := geometry_tile_owner(first_y, tile_height, rows)
	last := geometry_tile_owner(int(first_y) + height - 1, tile_height, rows)
	pad := int(math.ceil(f64(3 * sigma)))
	for row in first .. last + 1 {
		tile := blur_tile_span(row, first, last, first_y, tile_height, height)
		start, end := tile.work_range(pad)
		ink_top := math.max(start, int(ink_y))
		ink_bottom := math.min(end, int(ink_y) + ink_height)
		source := unsafe { src + start * pitch }
		target := unsafe { dst + tile.first * width * 4 }
		if ggshape.document_color_blur(source, width, i32(end - start), pitch, target, sigma,
			ink_x, i32(ink_top - start), ink_width, i32(ink_bottom - ink_top),
			backdrop: if backdrop != unsafe { nil } {
				unsafe { backdrop + tile.first * width * 4 }
			} else {
				unsafe { &u8(nil) }
			}
			backdrop_pitch: width * 4
			matrices: matrices
			draw_bounds: [i32(0), i32(tile.low - start), i32(0), i32(tile.high - start)]!
			output_y: i32(tile.first - start)
			output_height: i32(tile.last - tile.first)
		) == 0 {
			return 0
		}
	}
	return 1
}
