module main

import ggshape
import math
import platform

// A blur can spread color outside the canvas and a subsequent blur can
// bring it back. Include each tile's filter support before cropping its output.
// The native caller supplies the unpadded ink and a separate padded output.
@[export: 'vox_document_blur_chain']
fn draw_document_blur_chain(src &u8, pitch i32, dst &u8, width i32, height i32, bgra i32,
	operations &C.NativeCSSFilterOperation, count i32, scale f32, pad i32,
	first_x i32, first_y i32, tile_width i32, tile_height i32, columns i32, rows i32, backdrop &u8) i32 {
	if src == unsafe { nil } || dst == unsafe { nil } || operations == unsafe { nil }
		|| count < 1 || count > 16 || pad < 0 || pad > 16 * 3 * 64
		|| width <= 2 * pad || height <= 2 * pad || width > 16384 || height > 16384
		|| int(width) * height > 1024 * 1024 || pitch < (width - 2 * pad) * 4 {
		return 0
	}
	if count < 2 && operations.kind != 1 { return 0 }
	return draw_blur_tiles(src, pitch, dst, width, height, bgra, operations, count, scale,
		pad, first_x, first_y, tile_width, tile_height, columns, rows, backdrop, width * 4, none)
}

fn draw_blur_tiles(src &u8, pitch i32, dst &u8, width i32, height i32, bgra i32,
	operations &C.NativeCSSFilterOperation, count i32, scale f32, pad i32,
	first_x i32, first_y i32, tile_width i32, tile_height i32, columns i32, rows i32,
	backdrop &u8, output_pitch i32, tint ?[20]f32) i32 {
	mut blur_support := 0
	mut shadow_support := 0
	mut downsample := false
	mut shadow_index := -1
	mut shadows := 0
	mut wide_shadow := -1
	mut passes := 0
	for i := int(count) - 1; i >= 0; i-- {
		op := unsafe { operations[i] }
		if op.kind == 1 {
			if bgra != 0 || tint != none { return 0 }
			shadows++
			shadow_index = i
			extra := document_shadow_padding(&op, scale)
			if extra < 0 { return 0 }
			shadow_support += extra
			// A previously downsampled input can require two independent
			// evaluations. Bound the work to the cost of 16 ordinary shadows.
			passes = if wide_shadow >= 0 { 2 * passes + 1 } else { passes + 1 }
			if passes > 16 { return 0 }
			if wide_shadow < 0 && ggshape.color_blur_downsamples(op.third * scale) {
				wide_shadow = i
				downsample = true
			}
			continue
		}
		if op.kind != 0 { continue }
		sigma := op.first * scale
		if !(sigma >= .03 && sigma <= 64) { return 0 }
		blur_support += int(math.ceil(f64(3 * sigma)))
		downsample = downsample || ggshape.color_blur_downsamples(sigma)
	}
	if blur_support + shadow_support != pad || (pad == 0 && shadows == 0) { return 0 }
	if shadows > 0 {
		if blur_support == 0 {
			if backdrop != unsafe { nil } { return 0 }
		} else if shadows > 1 {
			return 0
		} else if shadow_index == 0 {
			// A blurred input needs separate grids for the translated
			// shadow and the foreground.
			if backdrop != unsafe { nil } { return 0 }
			return draw_blur_shadow(src, pitch, dst, width, height, operations, count, scale,
				pad, first_x, first_y, tile_width, tile_height, columns, rows)
		} else if shadow_index != count - 1
			|| unsafe { operations[shadow_index - 1].kind } != 0 { return 0 }
	}

	work := platform.begin_thread_scratch('CSS blur chain')
	defer { work.finish() }
	x := blur_axis(first_x, width, tile_width, columns, downsample)
	y := blur_axis(first_y, height, tile_height, rows, downsample)
	// The offset filter samples a one-pixel border around its input.
	// Expand the read footprint without changing tile ownership.
	border := if tint != none { 1 } else { 0 }
	halo := shadows + border
	mut pixels := []u8{len: int(width) * height * 4}
	for row in y.first .. y.last + 1 {
		vertical := y.span(row, first_y, height, border)
		sy, ey := vertical.work_range(pad + halo)
		for col in x.first .. x.last + 1 {
			horizontal := x.span(col, first_x, width, border)
			sx, ex := horizontal.work_range(pad + halo)
			stride := (ex - sx) * 4
			if row != y.first || col != x.first {
				unsafe { vmemset(pixels.data, 0, stride * (ey - sy)) }
			}
			left := math.max(sx, int(pad))
			right := math.min(ex, int(width - pad))
			for line in math.max(sy, int(pad)) .. math.min(ey, int(height - pad)) {
				unsafe {
					vmemcpy(&pixels[(line - sy) * stride + (left - sx) * 4],
						src + (line - pad) * pitch + (left - pad) * 4, (right - left) * 4)
				}
			}
			// A prior tile may have replaced part of the backdrop in dst.
			// Only the last pass reads it, and we keep only the disjoint
			// owned rectangle, so previously published pixels cannot bleed in.
			base := if backdrop != unsafe { nil } {
				unsafe { backdrop + sy * output_pitch + sx * 4 }
			} else {
				unsafe { &u8(nil) }
			}
			if !apply_blur_chain(horizontal, vertical, pixels.data, i32(ex - sx), i32(ey - sy),
				sx, sy, bgra, operations, count, scale, pad, base, output_pitch, tint,
				shadow_index, wide_shadow, blur_support) {
				return 0
			}
			for line in vertical.first .. vertical.last {
				unsafe {
					vmemcpy(dst + line * output_pitch + horizontal.first * 4,
						&pixels[(line - sy) * stride + (horizontal.first - sx) * 4],
						(horizontal.last - horizontal.first) * 4)
				}
			}
		}
	}
	return 1
}

struct BlurAxis {
	first int
	last  int
	step  int
}

fn (axis BlurAxis) span(index int, offset int, size int, border int) BlurTileSpan {
	tile := blur_tile_span(index, axis.first, axis.last, offset, axis.step, size)
	return BlurTileSpan{
		...tile
		low: tile.low - border
		high: tile.high + border
	}
}

fn blur_axis(offset int, size int, step int, count int, downsample bool) BlurAxis {
	if !downsample || step <= 2 || count < 1 { return BlurAxis{} }
	return BlurAxis{geometry_tile_owner(offset, step, count),
		geometry_tile_owner(offset + size - 1, step, count), step}
}

// Operations wrap their inputs. Group only contiguous color matrices,
// and keep adjacent wide blurs on their reduced grids.
fn apply_blur_chain(x BlurTileSpan, y BlurTileSpan, pixels &u8, width i32, height i32,
	sx int, sy int, bgra i32, operations &C.NativeCSSFilterOperation, count int, scale f32,
	pad int, backdrop &u8, backdrop_pitch i32, tint ?[20]f32, shadow_index int,
	wide_shadow int, blur_support int) bool {
	mut remaining := blur_support
	mut ink := BlurBounds{pad, pad, x.size - pad, y.size - pad}
	mut stop := count
	if shadow_index >= 0 {
		wanted := BlurBounds{x.low - remaining, y.low - remaining, x.high + remaining,
			y.high + remaining}
		tile := ShadowTile{width, height, sx, sy, ink, count, scale, wide_shadow}
		ink = tile.draw(pixels, operations, shadow_index, wanted) or { return false }
		stop = shadow_index
	}
	mut left, mut right := ink.left, ink.right
	mut top, mut bottom := ink.top, ink.bottom
	mut stages := []ggshape.ColorBlurStage{cap: count}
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
		for stop > 0 {
			// A color filter between two reduced grids maps the sample
			// read by the next blur, before that sample is stored as bytes.
			mut next := stop
			for next > 0 && unsafe { operations[next - 1].kind } != 0 {
				next--
			}
			if next == 0 || (next < stop && bgra != 0) { break }
			sigma := unsafe { operations[next - 1].first } * scale
			wide := ggshape.color_blur_downsamples(sigma)
			if stages.len > 0 && !wide { break }
			// Each pass expands the ink and reduces the support needed by the
			// next pass. Center the new grid on the tile's own input.
			ink_left := math.max(sx, math.max(left, x.low - remaining))
			ink_right := math.min(sx + int(width), math.min(right, x.high + remaining))
			ink_top := math.max(sy, math.max(top, y.low - remaining))
			ink_bottom := math.min(sy + int(height), math.min(bottom, y.high + remaining))
			stage := ggshape.ColorBlurStage{
				input_matrices: blur_color_matrices(unsafe { operations + next }, stop - next) or { return false }
				sigma: sigma
				ink_x: i32(ink_left - sx)
				ink_y: i32(ink_top - sy)
				ink_width: i32(ink_right - ink_left)
				ink_height: i32(ink_bottom - ink_top)
			}
			stages << stage
			stop = next - 1
			remaining -= int(math.ceil(f64(3 * sigma)))
			if !wide {
				// A full-resolution pass can leave unused padding. In
				// particular, a skipped near-identity resize uses sigma 4.
				// Carry the actual ink into the next sampling grid.
				radius := int(math.ceil(f64(3 * math.min(sigma, f32(4)))))
				left, right = ink_left - radius, ink_right + radius
				top, bottom = ink_top - radius, ink_bottom + radius
				break
			}
			dx := ggshape.wide_blur_outset(stage.ink_width, sigma)
			dy := ggshape.wide_blur_outset(stage.ink_height, sigma)
			left, right = ink_left - dx, ink_right + dx
			top, bottom = ink_top - dy, ink_bottom + dy
		}
		// The outer color filters operate on the final upsampled value,
		// before the backdrop is blended and before rounding to bytes.
		mut matrices := [][20]f32{}
		if remaining == 0 && stop > 0 && backdrop != unsafe { nil } {
			matrices = blur_color_matrices(operations, stop) or { return false }
			stop = 0
		}
		if remaining == 0 {
			if matrix := tint { matrices << matrix }
		}
		// Metal uploads the entire input before writing the result back.
		if ggshape.document_color_blurs(pixels, width, height, width * 4, pixels, stages,
			backdrop: if stop == 0 { backdrop } else { unsafe { &u8(nil) } }
			backdrop_pitch: backdrop_pitch
			matrices: matrices
		) == 0 {
			return false
		}
	}
	return remaining == 0
}
