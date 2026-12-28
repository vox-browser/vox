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

struct BlurBounds {
	left   int
	top    int
	right  int
	bottom int
}

fn (a BlurBounds) combine(b BlurBounds) BlurBounds {
	if a.left == a.right { return b }
	if b.left == b.right { return a }
	return BlurBounds{math.min(a.left, b.left), math.min(a.top, b.top),
		math.max(a.right, b.right), math.max(a.bottom, b.bottom)}
}

fn (a BlurBounds) expand(radius int) BlurBounds {
	return BlurBounds{a.left - radius, a.top - radius, a.right + radius, a.bottom + radius}
}

fn (a BlurBounds) offset(dx int, dy int) BlurBounds {
	return BlurBounds{a.left + dx, a.top + dy, a.right + dx, a.bottom + dy}
}

fn (a BlurBounds) coordinates() [4]i32 {
	return [i32(a.left), i32(a.top), i32(a.right), i32(a.bottom)]!
}

// Does this branch crop ink that the other branch still needs?
fn (ink BlurBounds) is_subset_request(output BlurBounds, sibling BlurBounds, support int) bool {
	return (sibling.left < output.left && ink.left < output.left - support)
		|| (sibling.right > output.right && ink.right > output.right + support)
		|| (sibling.top < output.top && ink.top < output.top - support)
		|| (sibling.bottom > output.bottom && ink.bottom > output.bottom + support)
}

struct FilterTile {
	width      i32
	height     i32
	sx         int
	sy         int
	source     BlurBounds
	count      int
	scale      f32
	split_input int
}

fn (tile FilterTile) draw(pixels &u8, operations &C.NativeCSSFilterOperation, index int,
	wanted BlurBounds) ?BlurBounds {
	if index == tile.count { return tile.source }
	op := unsafe { operations + index }
	// Map the requested output back through the offset sampler (which
	// reads an extra texel) and then through the shadow's blur kernel.
	dx, dy := shadow_device_offset(op, tile.scale)
	reach := int(math.ceil(f64(3 * (op.third * tile.scale)))) + 1
	output := wanted.offset(-dx, -dy)
	request := output.expand(reach)
	mut next := index + 1
	for next < tile.count && unsafe { operations[next].kind } != 1 {
		if unsafe { operations[next].kind } == 0 {
			return tile.blurred_shadow(pixels, operations, index, wanted)
		}
		next++
	}
	// A wide inner blur centers its sampling grid on the requested input.
	// The foreground and the translated mask can land on different grids.
	// Full-resolution inputs can share one evaluation of their union.
	if index < tile.split_input {
		work := platform.begin_thread_scratch('CSS shadow input')
		defer { work.finish() }
		mask := []u8{len: int(tile.width) * tile.height * 4}
		unsafe { vmemcpy(mask.data, pixels, mask.len) }
		mask_ink := tile.draw(mask.data, operations, next, request)?
		foreground := tile.draw(pixels, operations, next, wanted)?
		return tile.merge(pixels, mask.data, foreground, mask_ink, request, output, op, next - index - 1)
	}
	ink := tile.draw(pixels, operations, next, wanted.combine(request))?
	return tile.merge(pixels, pixels, ink, ink, request, output, op, next - index - 1)
}

// A blurred input needs two resolves. Append the shadow kernel to the mask's
// blur chain, then composite the original foreground over the translated mask.
// Both branches stay on their own sampling grids until their final resolve.
fn (tile FilterTile) blurred_shadow(pixels &u8, operations &C.NativeCSSFilterOperation,
	index int, wanted BlurBounds) ?BlurBounds {
	work := platform.begin_thread_scratch('CSS blurred shadow')
	defer { work.finish() }
	op := unsafe { operations + index }
	dx, dy := shadow_device_offset(op, tile.scale)
	stride := tile.width * 4
	shadow := []u8{len: int(stride) * tile.height}
	mask := []u8{len: shadow.len}
	unsafe { vmemcpy(mask.data, pixels, mask.len) }
	// Keep the original indices so the split point for inner shadows
	// stays valid. A sharp shadow needs only the tint.
	mut chain := []C.NativeCSSFilterOperation{len: tile.count}
	chain[index] = C.NativeCSSFilterOperation{kind: 0, first: op.third}
	for i in index + 1 .. tile.count {
		chain[i] = unsafe { operations[i] }
	}
	start := if op.third > 0 { index } else { index + 1 }
	request := wanted.offset(-dx, -dy).expand(1)
	// Compare the two requests at the shared input. The mask branch
	// already counts the shadow kernel in its remaining support.
	radius := int(math.ceil(f64(3 * (op.third * tile.scale))))
	ink := tile.apply(mask.data, chain.data, start, request, wanted.expand(-radius),
		0, shadow.data, stride, .shadow, shadow_tint(op))?
	left := math.max(0, int(dx))
	right := math.min(int(tile.width), int(tile.width + dx))
	if right > left {
		for row in math.max(0, int(dy)) .. math.min(int(tile.height), int(tile.height + dy)) {
			unsafe {
				vmemcpy(&shadow[row * stride + left * 4],
					&mask[(row - dy) * stride + (left - dx) * 4], (right - left) * 4)
			}
		}
	}
	foreground := tile.apply(pixels, operations, index + 1, wanted, request.expand(radius),
		0, shadow.data, stride, .shadow, none)?
	return foreground.combine(ink.offset(dx, dy))
}

fn (tile FilterTile) merge(pixels &u8, input &u8, foreground BlurBounds, ink BlurBounds,
	request BlurBounds, output BlurBounds, op &C.NativeCSSFilterOperation, input_count int) ?BlurBounds {
	width, height := tile.width, tile.height
	sx, sy := tile.sx, tile.sy
	scale := tile.scale
	dx, dy := shadow_device_offset(op, scale)
	sigma := op.third * scale
	radius := ggshape.color_blur_kernel_radius(sigma)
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
		mask := if opacity == 1 {
			input
		} else {
			mut coverage := []u8{len: shadow.len}
			for p := 3; p < coverage.len; p += 4 {
				coverage[p] = u8(unsafe { input[p] } * opacity + .5)
			}
			unsafe { &u8(coverage.data) }
		}
		if ggshape.document_color_blur(mask, width, height, width * 4, shadow.data, sigma,
			i32(left - sx), i32(top - sy), i32(right - left), i32(bottom - top),
			draw_bounds: output.offset(-sx, -sy).coordinates()
			resolve: .shadow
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
