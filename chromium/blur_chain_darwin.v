module main

import ggshape
import math
import platform

// A blur can spread color outside the canvas and a subsequent blur can
// bring it back. Keep the full support of each kernel until the final draw.
// The native caller supplies the unpadded ink and a separate padded output.
@[export: 'vox_document_blur_chain']
fn draw_document_blur_chain(src &u8, pitch i32, dst &u8, width i32, height i32, bgra i32,
	operations &C.NativeCSSFilterOperation, count i32, scale f32, pad i32,
	first_y i32, tile_height i32, rows i32) i32 {
	if src == unsafe { nil } || dst == unsafe { nil } || operations == unsafe { nil }
		|| count < 2 || count > 16 || pad < 1 || pad > 16 * 3 * 64
		|| width <= 2 * pad || height <= 2 * pad || width > 16384 || height > 16384
		|| int(width) * height > 1024 * 1024 || pitch < (width - 2 * pad) * 4 {
		return 0
	}
	mut support := 0
	mut downsample := false
	for i in 0 .. int(count) {
		op := unsafe { operations[i] }
		if op.kind != 0 { continue }
		sigma := op.first * scale
		if !(sigma >= .03 && sigma <= 64) { return 0 }
		support += int(math.ceil(f64(3 * sigma)))
		downsample = downsample || ggshape.color_blur_downsamples(sigma)
	}
	if support != pad { return 0 }

	work := platform.begin_thread_scratch('CSS blur chain')
	defer { work.finish() }
	tiled := downsample && tile_height > 2 && rows > 1
	first := if tiled { geometry_tile_owner(first_y, tile_height, rows) } else { 0 }
	last := if tiled { geometry_tile_owner(int(first_y) + height - 1, tile_height, rows) } else { 0 }
	stride := int(width) * 4
	mut pixels := []u8{len: stride * height}
	for row in first .. last + 1 {
		tile := blur_tile_rows(row, first, last, first_y, tile_height, height)
		start, end := tile.input_rows(pad)
		h := i32(end - start)
		if row != first { unsafe { vmemset(pixels.data, 0, stride * h) } }
		for y in math.max(start, int(pad)) .. math.min(end, int(height - pad)) {
			unsafe {
				vmemcpy(&pixels[(y - start) * stride + pad * 4], src + (y - pad) * pitch,
					stride - 8 * pad)
			}
		}
		if !tile.apply_blur_chain(pixels.data, width, h, start, bgra, operations, count, scale, pad) {
			return 0
		}
		unsafe {
			vmemcpy(dst + tile.top * stride, &pixels[(tile.top - start) * stride],
				(tile.bottom - tile.top) * stride)
		}
	}
	return 1
}

// Operations wrap their inputs. Group only contiguous color matrices,
// and keep adjacent wide blurs on their reduced grids.
fn (tile BlurTileRows) apply_blur_chain(pixels &u8, width i32, height i32, start int, bgra i32,
	operations &C.NativeCSSFilterOperation, count int, scale f32, pad int) bool {
	mut remaining := pad
	mut stages := []ggshape.ColorBlurStage{cap: count}
	mut stop := count
	for stop > 0 {
		mut begin := stop
		for begin > 0 && unsafe { operations[begin - 1].kind } != 0 {
			begin--
		}
		if stop > begin && apply_blur_colors(pixels, width, height, bgra,
			unsafe { operations + begin }, i32(stop - begin)) == 0 {
			return false
		}
		if begin == 0 { break }
		stages.clear()
		stop = begin
		mut top, mut end := remaining, tile.height - remaining
		for stop > 0 {
			op := unsafe { operations[stop - 1] }
			if op.kind != 0 { break }
			sigma := op.first * scale
			wide := ggshape.color_blur_downsamples(sigma)
			if stages.len > 0 && !wide { break }
			// Each pass expands the ink and reduces the support needed by the
			// next pass. Center the new grid on the tile's own input.
			input_top, input_end := tile.input_rows(remaining)
			ink_top := math.max(top, input_top)
			ink_end := math.min(end, input_end)
			stage := ggshape.ColorBlurStage{
				sigma: sigma
				ink_x: i32(remaining)
				ink_y: i32(ink_top - start)
				ink_width: i32(width - 2 * remaining)
				ink_height: i32(ink_end - ink_top)
			}
			stages << stage
			stop--
			remaining -= int(math.ceil(f64(3 * sigma)))
			if !wide { break }
			// Only the vertical extent can be cut asymmetrically by a tile.
			outset := stage.wide_vertical_outset()
			top, end = ink_top - outset, ink_end + outset
		}
		// Metal uploads the entire input before writing the result back.
		if ggshape.document_color_blurs(pixels, width, height, width * 4, pixels, stages) == 0 {
			return false
		}
	}
	return remaining == 0
}
