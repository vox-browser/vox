// vtest build: macos
module main

import math

fn test_wide_blur_samples_the_owning_tile_across_a_row_boundary() {
	// A 64x52 opaque rectangle at (688,199), with 21 pixels of padding.
	// Chromium's second tile reads from y=233 and publishes from y=255.
	// An uncropped filter instead gives 70/255 coverage on that first row.
	pitch := 120 * 4
	mut src := []u8{len: pitch * 94}
	for y in 21 .. 73 {
		for x in 21 .. 85 {
			i := y * pitch + x * 4
			src[i] = 255
			src[i + 3] = 255
		}
	}
	before := src.clone()
	mut dst := []u8{len: 106 * 94 * 4, init: 37}
	assert draw_document_color_blur(src.data, 106, 94, i32(pitch), dst.data, 7, 21, 21, 64, 52,
		178, 256, 3) == 1
	for i, alpha in [152, 138, 124, 110, 95, 82, 64, 52, 43, 34, 27, 20, 16, 12, 8, 6] {
		p := ((249 + i - 178) * 106 + 53) * 4
		assert math.abs(int(dst[p + 3]) - alpha) <= 1, 'y=${249 + i} coverage=${dst[p + 3]}'
	}
	for p := 0; p < dst.len; p += 4 {
		assert dst[p] == dst[p + 3]
		assert dst[p + 1] == 0 && dst[p + 2] == 0
	}
	// In an independent picture that fits on one tile, no input is cut.
	mut local := []u8{len: dst.len}
	assert draw_document_color_blur(src.data, 106, 94, i32(pitch), local.data, 7, 21, 21, 64,
		52, 0, 256, 1) == 1
	assert local[((255 - 178) * 106 + 53) * 4 + 3] in [u8(69), 70, 71]
	assert src == before
}

fn test_chromium_blur_chain_preserves_pitched_ink_and_tile_boundary_pixels() {
	// A 32x24 red/blue split at y=240. The 7px blur must read an extra
	// six pixels for the 2px blur that follows it, including across y=255.
	pitch := 36 * 4
	mut src := []u8{len: pitch * 24, init: 255}
	for y in 0 .. 24 {
		for x in 0 .. 32 {
			i := y * pitch + x * 4
			src[i + 1] = 0
			channel := if x < 16 { 2 } else { 0 }
			src[i + channel] = 0
		}
	}
	before := src.clone()
	ops := [C.NativeCSSFilterOperation{kind: 0, first: 2}, C.NativeCSSFilterOperation{kind: 0, first: 7}]
	mut dst := []u8{len: 86 * 78 * 4, init: 37}
	assert draw_document_blur_chain(src.data, i32(pitch), dst.data, 86, 78, 0,
		ops.data, 2, 1, 27, 213, 256, 3) == 1
	assert src == before
	// Chromium's RGB values over white at x=16 in the source.
	for y, rgb in [[138, 32, 149], [139, 35, 151], [141, 39, 152], [144, 45, 155], [149, 53, 159]] {
		p := ((253 + y - 213) * 86 + 43) * 4
		for c, expected in rgb {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - expected) <= 1, 'y=${253 + y} channel=${c} actual=${actual}'
		}
	}
}
