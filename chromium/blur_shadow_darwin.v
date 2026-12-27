module main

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
	if extra < 0 || extra > pad || (count == 1) != (extra == pad) { return 0 }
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
		if chain.len == 0 || draw_blur_tiles(src, pitch, shadow, width - 2 * inset,
			height - 2 * inset, 0, chain.data, i32(chain.len), scale, pad - inset,
			first_x + x, first_y + y, tile_width, tile_height, columns, rows, shadow, stride, tint) == 0 {
			return 0
		}
	}
	foreground := unsafe { dst + extra * stride + extra * 4 }
	if count > 1 {
		return draw_blur_tiles(src, pitch, foreground, width - 2 * extra, height - 2 * extra,
			0, unsafe { operations + 1 }, count - 1, scale, pad - extra, first_x + extra, first_y + extra,
			tile_width, tile_height, columns, rows, foreground, stride, none)
	}
	// A standalone shadow leaves the premultiplied source unchanged.
	for y in 0 .. int(height - 2 * pad) {
		for x in 0 .. int(width - 2 * pad) {
			s, d := y * pitch + 4 * x, y * stride + 4 * x
			unsafe {
				inverse := 255 - int(src[s + 3])
				for c in 0 .. 4 {
					foreground[d + c] = u8(int(src[s + c]) + (foreground[d + c] * inverse + 127) / 255)
				}
			}
		}
	}
	return 1
}

// A subsequent blur samples the merged foreground and shadow. Map its
// footprint back through the translation before centering the shadow grid.
// The offset sampler reads an extra texel on each side.
fn merge_tile_shadow(pixels &u8, width i32, height i32, x BlurTileSpan, y BlurTileSpan,
	sx int, sy int, pad int, remaining int, op &C.NativeCSSFilterOperation, scale f32) ?(int, int, int, int) {
	dx, dy := shadow_device_offset(op, scale)
	sigma := op.third * scale
	radius := int(math.ceil(f64(3 * sigma)))
	reach := remaining + radius + 1
	left := math.max(pad, x.low - dx - reach)
	right := math.min(x.size - pad, x.high - dx + reach)
	top := math.max(pad, y.low - dy - reach)
	bottom := math.min(y.size - pad, y.high - dy + reach)
	if right <= left || bottom <= top {
		return pad, pad, x.size - pad, y.size - pad
	}
	work := platform.begin_thread_scratch('CSS shadow before blur')
	defer { work.finish() }
	mut shadow := []u8{len: int(width) * height * 4}
	if sigma > 0 {
		if ggshape.document_color_blur(pixels, width, height, width * 4, shadow.data, sigma,
			i32(left - sx), i32(top - sy), i32(right - left), i32(bottom - top),
			backdrop: shadow.data
			backdrop_pitch: width * 4
			matrices: [shadow_tint(op)]
		) == 0 { return none }
	} else {
		// A sharp shadow takes its coverage directly from the input.
		for p := 0; p < shadow.len; p += 4 {
			a := unsafe { pixels[p + 3] } * op.alpha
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
	return math.min(pad, left + dx - rx), math.min(pad, top + dy - ry),
		math.max(x.size - pad, right + dx + rx), math.max(y.size - pad, bottom + dy + ry)
}
