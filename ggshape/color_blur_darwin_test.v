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
		assert document_color_blur(src.data, 32, 32, i32(pitch), dst.data, sigma, 16, 0, 16, 32) == 1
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

fn test_color_blur_resamples_about_the_ink_center_with_clipped_padding() {
	// Chromium alpha samples along the middle row of a 32x28 rectangle.
	// Keep only 13 pixels of padding on the left and none above it.
	pitch := 76 * 4
	mut src := []u8{len: pitch * 64}
	for y in 0 .. 28 {
		for x in 13 .. 45 {
			src[y * pitch + x * 4 + 2] = 255
			src[y * pitch + x * 4 + 3] = 255
		}
	}
	before := src.clone()
	mut dst := []u8{len: 64 * 64 * 4}
	expected := [
		[3, 36, 119, 139, 208, 250, 254],
		[17, 58, 112, 123, 167, 211, 224],
		[28, 62, 102, 110, 143, 178, 189],
		[37, 56, 73, 77, 89, 103, 107],
	]
	for index, sigma in [f32(5), 8, 10, 16] {
		assert document_color_blur(src.data, 64, 64, i32(pitch), dst.data, sigma, 13, 0, 32, 28) == 1
		for i, dx in [-12, -6, -1, 0, 4, 10, 16] {
			p := (14 * 64 + 13 + dx) * 4
			assert math.abs(int(dst[p + 3]) - expected[index][i]) <= 1, 'sigma=${sigma} dx=${dx} alpha=${dst[p + 3]}'
			assert dst[p + 2] == dst[p + 3]
			assert dst[p] == 0 && dst[p + 1] == 0
		}
	}
	assert src == before
}

fn test_wide_blur_resolves_each_padded_axis_on_the_device_subpixel_grid() {
	// Chromium 157, a 64x52 #4385bd rectangle on black. Both kernels
	// use an 88x76 padded texture. Exact inverse scaling rounds the red
	// channel up to 24 near the top and green up to 98 on the left.
	mut src := []u8{len: 90 * 78 * 4}
	for y in 13 .. 65 {
		for x in 13 .. 77 {
			p := (y * 90 + x) * 4
			for c, value in [u8(67), 133, 189, 255] {
				src[p + c] = value
			}
		}
	}
	mut dst := []u8{len: src.len}
	assert document_color_blur(src.data, 90, 78, 360, dst.data, 4.01, 13, 13, 64, 52) == 1
	for y in [11, 66] {
		assert dst[(y * 90 + 45) * 4] == 23
	}
	assert document_color_blur(src.data, 90, 78, 360, dst.data, 4.02, 13, 13, 64, 52) == 1
	for x in [15, 74] {
		assert dst[(39 * 90 + x) * 4 + 1] == 97
	}
}

fn test_wide_blur_snaps_both_halfway_edges_in_device_coordinates() {
	// Chromium 157, a 99x65 #4385ff rectangle on black. The vertical
	// half extent of 23 texels puts both edges halfway between steps
	// on the 1/256-pixel grid. Rounding about the center shifts samples.
	check_blur_grid_samples(99, 12.6015625, [[-7, -8, 0, 5], [34, 38, 2, 250], [74, 57, 2, 174]])
	// A 63x65 rectangle at this radius also checks the translation of
	// the padded texture. Dropping its border changes all three samples.
	check_blur_grid_samples(63, 10.2578125, [[39, -11, 0, 10], [56, 21, 1, 99], [10, 42, 2, 214]])
}

fn test_wide_blur_uses_the_reduced_sigma_of_each_axis() {
	// Chromium 157, #4385ff on black. At these three nearby radii the
	// vertical kernel rounds down on one edge, both edges, then neither.
	check_blur_grid_samples(99, 45.546, [[25, -53, 0, 6], [73, 117, 0, 5]])
	check_blur_grid_samples(99, 45.546875, [[25, -53, 0, 5], [18, 96, 0, 9], [73, 117, 0, 5]])
	check_blur_grid_samples(99, 45.547, [[25, -53, 0, 6], [73, 117, 0, 6]])
	check_blur_grid_samples(63, 45.546875, [[-16, -53, 1, 5], [78, 117, 1, 5]])
	// Transpose the rectangle and check the horizontal pass with a
	// green channel that lands on a byte boundary before the second pass.
	check_blur_rect_samples(65, 99, [u8(41), 42, 43, 255]!, 45.546875,
		[[-42, -42, 1, 1], [98, 49, 1, 6], [106, 140, 1, 1]])
}

fn check_blur_grid_samples(ink_width int, sigma f32, samples [][]int) {
	check_blur_rect_samples(ink_width, 65, [u8(67), 133, 255, 255]!, sigma, samples)
}

fn check_blur_rect_samples(ink_width int, ink_height int, rgba [4]u8, sigma f32, samples [][]int) {
	pad := int(math.ceil(3 * sigma))
	width, height := ink_width + 2 * pad, ink_height + 2 * pad
	mut src := []u8{len: width * height * 4}
	for y in pad .. pad + ink_height {
		for x in pad .. pad + ink_width {
			for c, value in rgba {
				src[(y * width + x) * 4 + c] = value
			}
		}
	}
	mut dst := []u8{len: src.len}
	bg := []u8{len: src.len}
	assert document_color_blur(src.data, i32(width), i32(height), i32(width * 4), dst.data,
		sigma, i32(pad), i32(pad), i32(ink_width), i32(ink_height),
		backdrop: bg.data
		backdrop_pitch: i32(width * 4)
	) == 1
	for sample in samples {
		p := ((pad + sample[1]) * width + pad + sample[0]) * 4
		assert dst[p + sample[2]] == sample[3], 'sigma=${sigma} sample=${sample}'
	}
}

fn test_wide_shadow_resolve_preserves_coverage_on_the_clipped_row() {
	// Chromium 157, a 400x39 #4385ff rectangle over black with a
	// transparent drop-shadow. Only the first row touches the clip.
	mut dst := []u8{len: 800 * 2 * 4}
	bg := []u8{len: dst.len}
	for i, sigma in [f32(50.125), 44.125, 32] {
		mut src := []u8{len: 800 * 256 * 4}
		top := [53, 1, 53][i]
		for y in top .. top + 39 {
			for x in 200 .. 600 {
				for c, value in [u8(67), 133, 255, 255] {
					src[(y * 800 + x) * 4 + c] = value
				}
			}
		}
		assert document_color_blur(src.data, 800, 256, 3200, dst.data, sigma, 200, i32(top), 400, 39,
			resolve: .shadow
			draw_bounds: [i32(0), 0, 800, 256]!
			output_height: 2
			backdrop: bg.data
			backdrop_pitch: 3200
		) == 1
		channel := [0, 2, 2][i]
		assert dst[400 * 4 + channel] == [7, 76, 14][i], 'sigma=${sigma}'
		assert dst[(800 + 400) * 4 + channel] == [8, 77, 14][i], 'sigma=${sigma}'
	}
}

fn test_first_resize_preserves_fractional_edges_independent_of_layer_padding() {
	// Chromium 157, a 52px square of #4385bd over black. Sampling the
	// padded layer directly rounds blue to 165 and green to 48.
	pitch := 96 * 4
	for pad in [0, 13, 32] {
		mut src := []u8{len: pitch * 84}
		for y in pad .. pad + 52 {
			for x in pad .. pad + 52 {
				p := y * pitch + x * 4
				for c, value in [u8(67), 133, 189, 255] {
					src[p + c] = value
				}
			}
		}
		mut dst := []u8{len: 84 * 84 * 4}
		assert document_color_blur(src.data, 84, 84, i32(pitch), dst.data, 4.015625,
			i32(pad), i32(pad), 52, 52) == 1
		center := pad + 26
		assert dst[((pad + 4) * 84 + center) * 4 + 2] == 164
		assert dst[(center * 84 + pad + 4) * 4 + 2] == 164
		if pad >= 2 {
			assert document_color_blur(src.data, 84, 84, i32(pitch), dst.data, 4.046875,
				i32(pad), i32(pad), 52, 52) == 1
			assert dst[((pad - 2) * 84 + center) * 4 + 1] == 47
			assert dst[(center * 84 + pad - 2) * 4 + 1] == 47
		}
	}
}

fn test_first_resize_includes_transparent_border_in_fractional_edge_rounding() {
	// Chromium 157, a 63x65 white rectangle over black. Without the
	// border the left edge samples round to 238, 243 and 138.
	mut src := []u8{len: 128 * 128 * 4}
	for y in 32 .. 32 + 65 {
		for x in 32 .. 32 + 63 {
			p := (y * 128 + x) * 4
			for c in 0 .. 4 {
				src[p + c] = 255
			}
		}
	}
	mut dst := []u8{len: src.len}
	left := (64 * 128 + 32) * 4
	assert document_color_blur(src.data, 128, 128, 512, dst.data, 5.609375, 32, 32, 63, 65) == 1
	assert dst[left + 8 * 4] == 239
	assert dst[left + 9 * 4] == 244
	assert document_color_blur(src.data, 128, 128, 512, dst.data, 4.421875, 32, 32, 63, 65) == 1
	assert dst[left] == 139
}

fn test_fractional_resize_maps_both_edges_inside_the_destination_border() {
	// Chromium 157, white over black. Omitting the destination border
	// gives 146 at the right edge and 213 and 136 near the bottom.
	assert white_blur_sample(32, 31, 7.359375, 30, 15) == 147
	assert white_blur_sample(63, 65, 6.390625, 31, 58) == 214
	assert white_blur_sample(52, 56, 6.390625, 26, 55) == 135
}

fn white_blur_sample(w i32, h i32, sigma f32, x int, y int) u8 {
	src := []u8{len: w * h * 4, init: 255}
	mut dst := []u8{len: src.len}
	assert document_color_blur(src.data, w, h, w * 4, dst.data, sigma, 0, 0, w, h) == 1
	return dst[(y * w + x) * 4]
}

fn test_fractional_resize_interpolates_across_both_triangles() {
	// Chromium 157, a 99x65 rectangle of repeating one-pixel stripes.
	// At this sampler boundary the two halves of the quad round differently.
	colors := [u32(0xffffff), 0, 0x62b5fc, 0xd52a02]
	mut src := []u8{len: 160 * 104 * 4}
	for y in 0 .. 65 {
		for x in 0 .. 99 {
			p := ((20 + y) * 160 + 31 + x) * 4
			color := colors[x % colors.len]
			src[p] = u8(color >> 16)
			src[p + 1] = u8(color >> 8)
			src[p + 2] = u8(color)
			src[p + 3] = 255
		}
	}
	mut dst := []u8{len: src.len}
	assert document_color_blur(src.data, 160, 104, 640, dst.data, 7.359375, 31, 20, 99, 65) == 1
	for i, y in [45, 59] {
		p := (y * 160 + 75) * 4
		assert dst[p + 1] == 121 + i
		assert dst[p + 2] == 129 + i
	}
	// Rounding the far endpoint before the inverse scale yields 128.
	assert document_color_blur(src.data, 160, 104, 640, dst.data, 5.015625, 31, 20, 99, 65) == 1
	assert dst[(52 * 160 + 64) * 4 + 2] == 127
	// Chromium 157 over #fea. This radius halves the source before
	// the fractional resize. A direct affine sample gives green 227
	// and 219 on opposite sides of the reduced quad.
	bg := [u8(255), 238, 170, 255]!
	backdrop := []u8{len: src.len, init: bg[index % 4]}
	assert document_color_blur(src.data, 160, 104, 640, dst.data, 12.03125, 31, 20, 99, 65,
		backdrop: backdrop.data
		backdrop_pitch: 640
	) == 1
	assert dst[(21 * 160 + 112) * 4 + 1] == 229
	assert dst[(42 * 160 + 111) * 4 + 1] == 221
}

fn test_color_blur_rounds_each_resize_from_the_original_extent() {
	// A 22px square first scales to 11px on a centered 12px grid.
	// Including the extra texel in the next resize raises the center
	// alpha from Chromium's 146 to 151. Also exercise four resizes.
	for index, sigma in [f32(9), 64] {
		w := [22, 92][index]
		h := [22, 75][index]
		src := []u8{len: w * h * 4, init: 255}
		mut dst := []u8{len: src.len}
		assert document_color_blur(src.data, i32(w), i32(h), i32(w * 4), dst.data, sigma,
			0, 0, i32(w), i32(h)) == 1
		row := h / 2 * w * 4
		assert math.abs(int(dst[row]) - [96, 48][index]) <= 1
		assert math.abs(int(dst[row + w / 2 * 4]) - [146, 59][index]) <= 1
	}
}

fn test_wide_blur_rounds_nearly_integral_grid_edges_before_padding() {
	// Chromium 157, 90x44 white over black. The reduced half-width is
	// 12.0008 at 14.999px and 12.0016 at 14.998px. Only the latter
	// needs an extra texel on each side.
	src := []u8{len: 90 * 44 * 4, init: 255}
	mut dst := []u8{len: src.len}
	for i, sigma in [f32(15), 14.999, 14.998] {
		assert document_color_blur(src.data, 90, 44, 360, dst.data, sigma, 0, 0, 90, 44) == 1
		row := 22 * 90 * 4
		assert dst[row] == [112, 112, 113][i]
		assert dst[row + 89 * 4] == dst[row]
		// A following blur must see the same extent as the texture.
		assert wide_blur_outset(90, sigma) == [45, 45, 49][i]
	}
	assert wide_blur_outset(69, 9.2) == 28
}

fn test_color_blur_rejects_invalid_or_oversized_inputs_before_writing() {
	mut src := []u8{len: 64}
	mut dst := []u8{len: 64, init: 37}
	for sigma in [f32(0), -1, 64.01, f32(math.nan()), f32(math.inf(1))] {
		assert document_color_blur(src.data, 4, 4, 16, dst.data, sigma, 0, 0, 4, 4) == 0
	}
	assert document_color_blur(src.data, 4, 4, 15, dst.data, 1, 0, 0, 4, 4) == 0
	assert document_color_blur(src.data, 4, 4, 16, dst.data, 8, 1, 0, 4, 4) == 0
	assert document_color_blur(src.data, 0, 4, 16, dst.data, 1, 0, 0, 4, 4) == 0
	assert document_color_blur(unsafe { nil }, 4, 4, 16, dst.data, 1, 0, 0, 4, 4) == 0
	wide := ColorBlurStage{5, 0, 0, 4, 4, [][20]f32{}}
	assert document_color_blurs(src.data, 4, 4, 16, dst.data, []) == 0
	assert document_color_blurs(src.data, 4, 4, 16, dst.data, [wide, ColorBlurStage{6, 1, 0, 4, 4, [][20]f32{}}]) == 0
	assert document_color_blurs(src.data, 4, 4, 16, dst.data, [wide, ColorBlurStage{2, 0, 0, 4, 4, [][20]f32{}}]) == 0
	assert document_color_blurs(src.data, 4, 4, 16, dst.data, []ColorBlurStage{len: 17, init: wide}) == 0
	assert dst.all(it == 37)
}

fn test_consecutive_wide_blurs_keep_the_reduced_grid_until_the_last_row_resolve() {
	// A 16px red/blue split with two 5px blurs. The second input includes
	// the first blur's 15px support on each side of the original square.
	mut src := []u8{len: 76 * 76 * 4}
	for y in 30 .. 46 {
		for x in 30 .. 46 {
			p := (y * 76 + x) * 4
			channel := if x < 38 { 0 } else { 2 }
			src[p + channel] = 255
			src[p + 3] = 255
		}
	}
	stages := [ColorBlurStage{5, 30, 30, 16, 16, [][20]f32{}}, ColorBlurStage{5, 15, 15, 46, 46, [][20]f32{}}]
	mut full := []u8{len: src.len}
	mut part := []u8{len: 76 * 8 * 4, init: 37}
	assert document_color_blurs(src.data, 76, 76, 304, full.data, stages) == 1
	assert document_color_blurs(src.data, 76, 76, 304, part.data, stages,
		output_y: 22
		output_height: 7
	) == 1
	for i in 0 .. 7 * 304 {
		assert math.abs(int(part[i]) - int(full[22 * 304 + i])) <= 1
	}
	assert part[7 * 304..].all(it == 37)
	// Chromium over white. Upsampling between the blurs shifts the red
	// channel by two at the outer samples and the blue channel at the inner one.
	for i, rgb in [[249, 233, 240], [240, 233, 249], [224, 181, 211]] {
		p := ([22, 22, 28][i] * 76 + [32, 43, 35][i]) * 4
		for c, value in rgb {
			actual := int(full[p + c]) + 255 - full[p + 3]
			assert math.abs(actual - value) <= 1, 'sample=${i} channel=${c} actual=${actual}'
		}
	}
}

fn test_color_blur_resolves_only_requested_rows() {
	mut src := []u8{len: 40 * 48 * 4}
	for i in 12 * 40 * 4 .. 22 * 40 * 4 {
		src[i] = 255
	}
	mut full := []u8{len: src.len}
	mut part := []u8{len: src.len, init: 37}
	assert !color_blur_downsamples(4.001)
	assert color_blur_downsamples(4.5)
	for sigma in [f32(5), 9, 16] {
		assert document_color_blur(src.data, 40, 48, 160, full.data, sigma, 0, 12, 40, 10) == 1
		assert document_color_blur(src.data, 40, 48, 160, part.data, sigma, 0, 12, 40, 10,
			output_y: 19
			output_height: 11
		) == 1
		for i in 0 .. 11 * 160 {
			assert math.abs(int(part[i]) - int(full[19 * 160 + i])) <= 1
		}
		assert part[11 * 160..].all(it == 37)
	}
	assert document_color_blur(src.data, 40, 48, 160, part.data, 5, 0, 12, 40, 10,
		output_y: 47
		output_height: 2
	) == 0
}

fn test_color_blur_composites_pitched_backdrop_without_touching_padding() {
	// Red over translucent green. The output is a slice of the image,
	// with its backdrop already offset to the requested rows.
	mut src := []u8{len: 32 * 32 * 4}
	for y in 8 .. 24 {
		for x in 8 .. 24 {
			p := (y * 32 + x) * 4
			src[p] = 255
			src[p + 3] = 255
		}
	}
	mut base := []u8{len: 36 * 4 * 4, init: 37}
	for y in 0 .. 4 {
		for x in 0 .. 32 {
			p := (y * 36 + x) * 4
			base[p] = 0
			base[p + 1] = u8(32 * (y + 1))
			base[p + 2] = 0
			base[p + 3] = base[p + 1]
		}
	}
	before := base.clone()
	mut dst := []u8{len: 32 * 5 * 4, init: 37}
	assert document_color_blur(src.data, 32, 32, 128, dst.data, 7, 8, 8, 16, 16,
		output_y: 14
		output_height: 4
		backdrop: base.data
		backdrop_pitch: 127
	) == 0
	assert dst.all(it == 37)
	assert document_color_blur(src.data, 32, 32, 128, dst.data, 7, 8, 8, 16, 16,
		output_y: 14
		output_height: 4
		backdrop: base.data
		backdrop_pitch: 144
	) == 1
	for y in 0 .. 4 {
		for x in 0 .. 32 {
			p := (y * 32 + x) * 4
			green := (255 - int(dst[p])) * (y + 1) * 32 / 255
			assert math.abs(int(dst[p + 1]) - green) <= 1
			assert dst[p + 2] == 0
			assert math.abs(int(dst[p + 3]) - dst[p] - dst[p + 1]) <= 1
		}
	}
	assert dst[32 * 4 * 4..].all(it == 37)
	assert base == before
}

fn test_wide_blur_clamps_each_straight_color_matrix_before_blending() {
	// Half-opaque red over green. Double red, clamp, then halve red and
	// alpha. Applying the matrices to premultiplied bytes gives too much red.
	mut src := []u8{len: 64 * 64 * 4}
	mut base := []u8{len: src.len}
	for i in 0 .. 64 * 64 {
		src[i * 4] = 128
		src[i * 4 + 3] = 128
		base[i * 4 + 1] = 255
		base[i * 4 + 3] = 255
	}
	matrices := [
		[f32(2), 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0]!,
		[f32(.5), 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, .5, 0]!,
	]
	mut dst := []u8{len: src.len, init: 37}
	assert document_color_blur(src.data, 64, 64, 256, dst.data, 6, 0, 0, 64, 64,
		matrices: matrices
	) == 0
	assert dst.all(it == 37)
	assert document_color_blur(src.data, 64, 64, 256, dst.data, 6, 0, 0, 64, 64,
		matrices: matrices
		backdrop: base.data
		backdrop_pitch: 256
	) == 1
	p := (32 * 64 + 32) * 4
	for c, value in [32, 191, 0, 255] {
		assert math.abs(int(dst[p + c]) - value) <= 1
	}
}

fn test_full_resolution_blur_rounds_before_the_composite_matrix() {
	// Amplify the red channel of a low-contrast edge to make even a
	// fraction of a byte of intermediate rounding visible.
	mut src := []u8{len: 32 * 32 * 4}
	for i in 0 .. 32 * 32 {
		if i % 32 >= 16 { src[i * 4] = 16 }
		src[i * 4 + 3] = 255
	}
	mut resolved := []u8{len: src.len}
	mut dst := []u8{len: src.len}
	base := []u8{len: src.len}
	matrices := [[f32(8), 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0]!]
	for sigma in [f32(.5), 1, 2, 4] {
		assert document_color_blur(src.data, 32, 32, 128, resolved.data, sigma, 0, 0, 32, 32) == 1
		assert document_color_blur(src.data, 32, 32, 128, dst.data, sigma, 0, 0, 32, 32,
			matrices: matrices
			backdrop: base.data
			backdrop_pitch: 128
		) == 1
		for x in 12 .. 20 {
			p := (16 * 32 + x) * 4
			assert dst[p] == resolved[p] * 8, 'sigma=${sigma} x=${x}'
		}
	}
}

fn test_subset_blur_interpolates_transparent_edges_without_reading_adjacent_pixels() {
	// A clipped 2px blur over opaque red. The source outside the
	// requested extent is deliberately green, including the row padding.
	mut src := []u8{len: 36 * 32 * 4}
	for y in 0 .. 32 {
		for x in 0 .. 36 {
			p := (y * 36 + x) * 4
			if x >= 8 && x < 24 && y >= 8 && y < 24 {
				src[p] = 181
			} else {
				src[p + 1] = 255
			}
			src[p + 3] = 255
		}
	}
	mut dst := []u8{len: 32 * 32 * 4}
	assert document_color_blur(src.data, 32, 32, 144, dst.data, 2, 8, 8, 16, 16,
		subset: true) == 1
	for i, value in [41, 140, 140, 41] {
		at := [6, 9, 22, 25][i]
		for p in [(at * 32 + 16) * 4, (16 * 32 + at) * 4] {
			assert dst[p] == value, 'at=${at} red=${dst[p]}'
			assert dst[p + 1] == 0
		}
	}
}

fn test_subset_blur_inset_matches_chromium_at_byte_rounding_boundaries() {
	// Chromium 157, solid colors over black with a transparent shadow
	// crossing a raster tile. Clamping exactly at the outer texel center
	// rounds these samples up to 177 and 129.
	mut src := []u8{len: 32 * 32 * 4}
	for i in 0 .. 32 * 32 {
		src[i * 4] = 198
		src[i * 4 + 1] = 203
		src[i * 4 + 3] = 255
	}
	mut dst := []u8{len: src.len}
	for c, sigma in [f32(1.25), 1.5] {
		assert document_color_blur(src.data, 32, 32, 128, dst.data, sigma, 8, 8, 16, 16,
			subset: true) == 1
		for edge in [9 - c, 22 + c] {
			for p in [(edge * 32 + 16) * 4, (16 * 32 + edge) * 4] {
				assert dst[p + c] == [176, 128][c], 'sigma=${sigma} edge=${edge} got=${dst[p + c]}'
			}
		}
	}
}

fn test_single_texel_blur_subset_samples_only_the_texel_center() {
	mut src := []u8{len: 16 * 16 * 4}
	center := (8 * 16 + 8) * 4
	for i in 0 .. 16 * 16 {
		src[i * 4 + 1] = 255
		src[i * 4 + 3] = 255
	}
	src[center] = 255
	src[center + 1] = 0
	mut dst := []u8{len: src.len}
	assert document_color_blur(src.data, 16, 16, 64, dst.data, 1.5, 8, 8, 1, 1,
		subset: true) == 1
	// Each axis contributes the center weight of the 1.5px kernel.
	assert dst[center] == 18
	assert dst[center + 3] == 18
	for i in 0 .. 16 * 16 {
		assert dst[i * 4 + 1] == 0
	}
}
