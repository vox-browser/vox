// vtest build: macos
module ggshape

import math

fn test_color_blur_matches_chromium_edge_and_preserves_premultiplication() {
	// A red edge over transparent black. The reference is the alpha
	// recovered from Chromium's black rectangle on a white page.
	pitch := 36 * 4
	mut src := []u8{len: pitch * 32, init: 255}
	for y in 0 .. 32 {
		for x in 0 .. 32 {
			i := y * pitch + x * 4
			src[i] = if x < 16 { u8(0) } else { u8(255) }
			src[i + 1] = 0
			src[i + 2] = 0
			src[i + 3] = src[i]
		}
	}
	before := src.clone()
	mut dst := []u8{len: 32 * 32 * 4}
	for index, sigma in [f32(.4), .5, 1, 2, 4] {
		assert document_color_blur(src.data, 32, 32, i32(pitch), dst.data, sigma) == 1
		edge := [10, 27, 76, 102, 115][index]
		i := (16 * 32 + 15) * 4
		assert math.abs(int(dst[i]) - edge) <= 1, 'sigma=${sigma} alpha=${dst[i]}'
		assert math.abs(int(dst[i + 4]) - (255 - edge)) <= 1
		for p := 0; p < dst.len; p += 4 {
			assert dst[p] == dst[p + 3]
			assert dst[p + 1] == 0 && dst[p + 2] == 0
		}
		// Transparent sampling beyond the canvas, without edge extension.
		assert dst[31 * 4] < dst[(16 * 32 + 31) * 4]
	}
	assert src == before
}

fn test_color_blur_rejects_invalid_or_downsampled_inputs_before_writing() {
	mut src := []u8{len: 64}
	mut dst := []u8{len: 64, init: 37}
	for sigma in [f32(0), -1, 4.01, f32(math.nan()), f32(math.inf(1))] {
		assert document_color_blur(src.data, 4, 4, 16, dst.data, sigma) == 0
	}
	assert document_color_blur(src.data, 4, 4, 15, dst.data, 1) == 0
	assert document_color_blur(src.data, 0, 4, 16, dst.data, 1) == 0
	assert document_color_blur(unsafe { nil }, 4, 4, 16, dst.data, 1) == 0
	assert dst.all(it == 37)
}
