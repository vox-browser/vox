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
