module main

import cpuraster
import ggshape
import math
import platform

// Chromium floors each signed offset after device scaling. Use the same
// translation for padding, tile selection and the destination origin.
fn shadow_device_offset(op &C.NativeCSSFilterOperation, scale f32) (i32, i32) {
	return i32(math.floor(op.first * scale)), i32(math.floor(op.second * scale))
}

@[export: 'vox_document_shadow_padding']
fn document_shadow_padding(op &C.NativeCSSFilterOperation, scale f32) i32 {
	sigma := op.third * scale
	if !(math.abs(op.first * scale) <= 1024 && math.abs(op.second * scale) <= 1024)
		|| !(sigma == 0 || (sigma >= .03 && sigma <= 64)) {
		return -1
	}
	dx, dy := shadow_device_offset(op, scale)
	return math.max(math.abs(dx), math.abs(dy)) + i32(math.ceil(f64(3 * sigma)))
}

fn shadow_tint(op &C.NativeCSSFilterOperation) [20]f32 {
	return [f32(0), 0, 0, 0, op.red, 0, 0, 0, 0, op.green,
		0, 0, 0, 0, op.blue, 0, 0, 0, op.alpha, 0]!
}

// CSS drop-shadow paints two copies of its input. The translated copy
// gets an additional blur and a constant color masked by its final alpha.
// Merge them on transparent pixels before drawing onto the document.
fn draw_blur_shadow(src &u8, pitch i32, dst &u8, width i32, height i32,
	operations &C.NativeCSSFilterOperation, count i32, scale f32, pad i32,
	first_x i32, first_y i32, tile_width i32, tile_height i32, columns i32, rows i32) i32 {
	extra := document_shadow_padding(operations, scale)
	if extra < 0 || extra >= pad || count < 2 { return 0 }
	work := platform.begin_thread_scratch('CSS drop shadow')
	defer { work.finish() }
	op := unsafe { operations[0] }
	dx, dy := shadow_device_offset(operations, scale)
	stride := width * 4
	unsafe { vmemset(dst, 0, int(height) * stride) }
	if op.alpha > 0 {
		// Replace the straight RGB channels and scale the sample's alpha.
		tint := shadow_tint(operations)
		inset := math.max(math.abs(dx), math.abs(dy))
		x, y := inset + dx, inset + dy
		shadow := unsafe { dst + y * stride + x * 4 }
		mut chain := []C.NativeCSSFilterOperation{cap: int(count)}
		if op.third > 0 {
			chain << C.NativeCSSFilterOperation{kind: 0, first: op.third}
		}
		for i in 1 .. int(count) {
			chain << unsafe { operations[i] }
		}
		if draw_blur_tiles(src, pitch, shadow, width - 2 * inset,
			height - 2 * inset, 0, chain.data, i32(chain.len), scale, pad - inset,
			first_x + x, first_y + y, tile_width, tile_height, columns, rows, shadow, stride, tint) == 0 {
			return 0
		}
	}
	foreground := unsafe { dst + extra * stride + extra * 4 }
	return draw_blur_tiles(src, pitch, foreground, width - 2 * extra, height - 2 * extra,
		0, unsafe { operations + 1 }, count - 1, scale, pad - extra, first_x + extra, first_y + extra,
		tile_width, tile_height, columns, rows, foreground, stride, none)
}

struct BlurBounds {
	left   int
	top    int
	right  int
	bottom int
}

fn (a BlurBounds) combine(b BlurBounds) BlurBounds {
	return BlurBounds{math.min(a.left, b.left), math.min(a.top, b.top),
		math.max(a.right, b.right), math.max(a.bottom, b.bottom)}
}

struct ShadowTile {
	width      i32
	height     i32
	sx         int
	sy         int
	source     BlurBounds
	count      int
	scale      f32
	wide_inner int
}

fn (tile ShadowTile) draw(pixels &u8, operations &C.NativeCSSFilterOperation, index int,
	wanted BlurBounds) ?BlurBounds {
	if index == tile.count { return tile.source }
	op := unsafe { operations + index }
	// Map the requested output back through the offset sampler (which
	// reads an extra texel) and then through the shadow's blur kernel.
	dx, dy := shadow_device_offset(op, tile.scale)
	reach := int(math.ceil(f64(3 * (op.third * tile.scale)))) + 1
	request := BlurBounds{wanted.left - dx - reach, wanted.top - dy - reach,
		wanted.right - dx + reach, wanted.bottom - dy + reach}
	mut next := index + 1
	for next < tile.count && unsafe { operations[next].kind } != 1 {
		next++
	}
	// A wide inner blur centers its sampling grid on the requested input.
	// The foreground and the translated mask can land on different grids.
	// Full-resolution inputs can share one evaluation of their union.
	if index < tile.wide_inner {
		work := platform.begin_thread_scratch('CSS shadow input')
		defer { work.finish() }
		mut copy := []u8{len: int(tile.width) * tile.height * 4}
		unsafe { vmemcpy(copy.data, pixels, copy.len) }
		mask_ink := tile.draw(copy.data, operations, next, request)?
		foreground := tile.draw(pixels, operations, next, wanted)?
		return tile.merge(pixels, copy.data, foreground, mask_ink, request, op, next - index - 1)
	}
	ink := tile.draw(pixels, operations, next, wanted.combine(request))?
	return tile.merge(pixels, pixels, ink, ink, request, op, next - index - 1)
}

fn (tile ShadowTile) merge(pixels &u8, input &u8, foreground BlurBounds, ink BlurBounds,
	request BlurBounds, op &C.NativeCSSFilterOperation, input_count int) ?BlurBounds {
	width, height := tile.width, tile.height
	sx, sy := tile.sx, tile.sy
	scale := tile.scale
	dx, dy := shadow_device_offset(op, scale)
	sigma := op.third * scale
	radius := int(math.ceil(f64(3 * sigma)))
	left := math.max(sx, math.max(ink.left, request.left))
	right := math.min(sx + int(width), math.min(ink.right, request.right))
	top := math.max(sy, math.max(ink.top, request.top))
	bottom := math.min(sy + int(height), math.min(ink.bottom, request.bottom))
	if right <= left || bottom <= top {
		if input_count > 0 && apply_blur_colors(pixels, width, height, 0,
			unsafe { op + 1 }, i32(input_count)) == 0 { return none }
		return foreground
	}
	work := platform.begin_thread_scratch('CSS shadow tile')
	defer { work.finish() }
	// The blur reads a byte mask, but the foreground is color-filtered
	// directly into the merge. Rounding both copies first loses coverage.
	matrices := blur_color_matrices(unsafe { op + 1 }, input_count) or { return none }
	mut opacity := f32(1)
	mut filters := []cpuraster.MatrixColorFilter{cap: input_count}
	for matrix in matrices {
		// CSS color filters preserve alpha except for opacity().
		opacity *= matrix[18]
		filters << cpuraster.MatrixColorFilter{matrix: matrix, clamp: true}
	}
	filter := cpuraster.ColorFilter{filters: filters}
	mut shadow := []u8{len: int(width) * height * 4}
	if sigma > 0 {
		mut mask := input
		if opacity != 1 {
			mut coverage := []u8{len: shadow.len}
			for p := 3; p < coverage.len; p += 4 {
				coverage[p] = u8(unsafe { input[p] } * opacity + .5)
			}
			mask = coverage.data
		}
		if ggshape.document_color_blur(mask, width, height, width * 4, shadow.data, sigma,
			i32(left - sx), i32(top - sy), i32(right - left), i32(bottom - top),
			backdrop: shadow.data
			backdrop_pitch: width * 4
			matrices: [shadow_tint(op)]
		) == 0 { return none }
	} else {
		// A sharp shadow takes its coverage directly from the input.
		for p := 0; p < shadow.len; p += 4 {
			a := unsafe { input[p + 3] } * opacity * op.alpha
			shadow[p] = u8(a * op.red + .5)
			shadow[p + 1] = u8(a * op.green + .5)
			shadow[p + 2] = u8(a * op.blue + .5)
			shadow[p + 3] = u8(a + .5)
		}
	}
	for row in math.max(0, int(dy)) .. math.min(int(height), int(height + dy)) {
		for col in math.max(0, int(dx)) .. math.min(int(width), int(width + dx)) {
			p := (row * width + col) * 4
			q := p - (dy * width + dx) * 4
			unsafe {
				if input_count > 0 && pixels[p + 3] != 0 {
					inv := f32(1) / 255
					color := filter.apply([pixels[p] * inv, pixels[p + 1] * inv,
						pixels[p + 2] * inv, pixels[p + 3] * inv]!, false)
					for c in 0 .. 4 {
						pixels[p + c] = u8(color[c] * 255 + shadow[q + c] * (1 - color[3]) + .5)
					}
					continue
				}
				inverse := 255 - int(pixels[p + 3])
				for c in 0 .. 4 {
					pixels[p + c] = u8(int(pixels[p + c]) + (shadow[q + c] * inverse + 127) / 255)
				}
			}
		}
	}
	// The outer sampling grid is centered on the union of both images.
	wide := ggshape.color_blur_downsamples(sigma)
	rx := if wide { ggshape.wide_blur_outset(i32(right - left), sigma) } else { radius }
	ry := if wide { ggshape.wide_blur_outset(i32(bottom - top), sigma) } else { radius }
	return foreground.combine(BlurBounds{left + dx - rx, top + dy - ry, right + dx + rx, bottom + dy + ry})
}
