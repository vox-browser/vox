// vtest build: macos
module main

import layout
import math
import painting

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
		178, 256, 3, unsafe { nil }, unsafe { nil }, 0) == 1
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
		52, 0, 256, 1, unsafe { nil }, unsafe { nil }, 0) == 1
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
		ops.data, 2, 1, 27, 0, 213, 0, 256, 0, 3, unsafe { nil }) == 1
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

fn test_adjacent_wide_blurs_round_reduced_coverage_before_clipping_the_next_input() {
	// A 32x24 red/blue split centered on the y=255 tile boundary.
	// At sigma 7, the reduced half-height rounds up from 48/7 to 7.
	// Including the kernel, that reaches 33.25 device pixels from center.
	mut src := []u8{len: 32 * 24 * 4}
	for i in 0 .. 32 * 24 {
		channel := if i % 32 < 16 { 0 } else { 2 }
		src[i * 4 + channel] = 255
		src[i * 4 + 3] = 255
	}
	ops := [C.NativeCSSFilterOperation{kind: 0, first: 5},
		C.NativeCSSFilterOperation{kind: 0, first: 6},
		C.NativeCSSFilterOperation{kind: 0, first: 7}]
	// The chain is stored outermost first. Chromium samples over white,
	// including symmetric pixels on either side of the tile boundary.
	mut dst := []u8{len: 140 * 132 * 4}
	assert draw_document_blur_chain(src.data, 128, dst.data, 140, 132, 0,
		ops.data, 3, 1, 54, 0, 189, 0, 256, 0, 3, unsafe { nil }) == 1
	for i, rgb in [[252, 231, 233], [232, 229, 251], [169, 87, 173]] {
		x := 70 + [-18, 16, 0][i]
		dy := [21, 21, 1][i]
		for y in [66 - dy, 65 + dy] {
			p := (y * 140 + x) * 4
			for c, expected in rgb {
				actual := int(dst[p + c]) + 255 - dst[p + 3]
				assert math.abs(actual - expected) <= 1, 'x=${x} y=${y} channel=${c} actual=${actual}'
			}
		}
	}
}

fn test_repeated_wide_blurs_clip_the_intermediate_grid_to_the_physical_tile() {
	// A 64x52 red/blue split with 201 pixels of total blur support.
	// Chromium's 800px viewport uses an 832px tile. Even with just one
	// column, the next grid is centered on the part needed by that tile.
	mut src := []u8{len: 64 * 52 * 4}
	for i in 0 .. 64 * 52 {
		channel := if i % 64 < 32 { 0 } else { 2 }
		src[i * 4 + channel] = 255
		src[i * 4 + 3] = 255
	}
	ops := [C.NativeCSSFilterOperation{kind: 0, first: 22},
		C.NativeCSSFilterOperation{kind: 0, first: 45}]
	mut dst := []u8{len: 466 * 454 * 4}
	// Source origin, sample offset from that origin, and RGB over white.
	for sample in [[0, 99, 23, -28, 241, 226, 240], [736, 99, 53, 17, 229, 210, 235],
		[368, 0, -21, 0, 246, 228, 238]] {
		// Reproduce the same left and right cuts at an internal seam.
		// The second column starts at 254 and the first ends at 256.
		for columns in [1, 2] {
			if columns == 2 && sample[1] == 0 { continue }
			width := if columns == 1 { 832 } else { 256 }
			x := if columns == 1 { sample[0] } else if sample[0] == 0 { 254 } else { 160 }
			assert draw_document_blur_chain(src.data, 256, dst.data, 466, 454, 0, ops.data, 2,
				1, 201, i32(x - 201), i32(sample[1] - 201), i32(width), 256, i32(columns), 3, unsafe { nil }) == 1
			p := ((201 + sample[3]) * 466 + 201 + sample[2]) * 4
			for c in 0 .. 3 {
				actual := int(dst[p + c]) + 255 - dst[p + 3]
				assert math.abs(actual - sample[4 + c]) <= 1, 'x=${x} y=${sample[1]} channel=${c} actual=${actual}'
			}
		}
	}
}

fn test_blur_tile_columns_share_borders_but_publish_each_pixel_once() {
	// The padded image starts at x=22. Columns overlap at x=254 and 255.
	x := blur_axis(22, 466, 256, 3, true)
	assert x.first == 0 && x.last == 1
	left := blur_tile_span(0, x.first, x.last, 22, x.step, 466)
	right := blur_tile_span(1, x.first, x.last, 22, x.step, 466)
	assert left.first == 0 && left.last == 233
	assert right.first == left.last && right.last == 466
	assert left.high == 234 && right.low == 232
	start, end := right.work_range(201)
	assert start == 31 && end == 466
}

fn test_blur_chain_blends_only_the_final_sample_into_each_owned_tile_pixel() {
	// Chromium draws eight black 64x52 rectangles at (368,99) over white.
	// Resolving to transparent bytes before each blend darkens the fringe
	// by up to seven levels. The output doubles as the next backdrop.
	mut src := []u8{len: 64 * 52 * 4}
	for i in 0 .. 64 * 52 {
		src[4 * i + 3] = 255
	}
	ops := [C.NativeCSSFilterOperation{kind: 0, first: 22},
		C.NativeCSSFilterOperation{kind: 0, first: 45}]
	mut dst := []u8{len: 466 * 454 * 4, init: 255}
	for _ in 0 .. 8 {
		assert draw_document_blur_chain(src.data, 256, dst.data, 466, 454, 0, ops.data, 2,
			1, 201, 167, -102, 832, 256, 1, 3, dst.data) == 1
	}
	for sample in [[334, 0, 246], [300, 51, 230], [240, 121, 254], [400, 125, 46],
		[526, 187, 246], [400, 254, 239], [400, 255, 239]] {
		p := ((sample[1] + 102) * 466 + sample[0] - 167) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[2]) <= 1, 'x=${sample[0]} y=${sample[1]} channel=${c}'
		}
		assert dst[p + 3] == 255
	}
}

fn test_outer_opacity_is_applied_once_after_both_wide_blurs() {
	mut src := []u8{len: 64 * 52 * 4}
	for i in 0 .. 64 * 52 {
		src[4 * i + 3] = 255
	}
	ops := [
		C.NativeCSSFilterOperation{kind: 2, first: .5, second: f32(int(painting.ColorFilterType.opacity))},
		C.NativeCSSFilterOperation{kind: 0, first: 22},
		C.NativeCSSFilterOperation{kind: 0, first: 45},
	]
	mut dst := []u8{len: 466 * 454 * 4, init: 255}
	for _ in 0 .. 8 {
		assert draw_document_blur_chain(src.data, 256, dst.data, 466, 454, 0, ops.data, 3,
			1, 201, 167, -102, 832, 256, 1, 3, dst.data) == 1
	}
	// Chromium over white. In the fringe, the unrounded alpha times
	// opacity stays below half a level for each draw.
	for sample in [[307, 0, 255], [437, 108, 139], [274, 158, 247], [268, 208, 255]] {
		p := ((sample[1] + 102) * 466 + sample[0] - 167) * 4
		assert math.abs(int(dst[p]) - sample[2]) <= 1
		assert dst[p + 3] == 255
	}
}

fn split_blur_rectangle() []u8 {
	mut src := []u8{len: 64 * 52 * 4}
	for i in 0 .. 64 * 52 {
		rgba := if i % 64 < 32 { [u8(35), 91, 240, 255]! } else { [u8(181), 34, 24, 191]! }
		for c in 0 .. 4 {
			src[4 * i + c] = rgba[c]
		}
	}
	return src
}

fn test_sparse_shadow_rows_share_the_root_blur_grid_until_composited() {
	// Without a painted background the layerizer splits the distant rows
	// into separate 704x64 chunks. The blur still crosses y=255 and y=509.
	root := chromium_raster_grid([], 800, 600, 800, 600, 0, 0, 1)
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 7},
		C.NativeCSSFilterOperation{kind: 1, first: 4.5, second: -3.25,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(168) / 255},
	]
	for sample in [[199, 67, 255, 202, 214, 250], [499, 60, 494, 177, 192, 237]] {
		local := DocumentGeometryGrid{width: 704, height: 64, columns: 1, rows: 1,
			origin_x: 48, origin_y: f64(sample[0])}
		grid := picture_raster_grid(local, root, &layout.ChromiumRasterLayer{})
		assert grid.clips_negative_origin
		assert grid.rows == 3
		top := i32(sample[0] - 25)
		mut dst := []u8{len: 114 * 102 * 4, init: 255}
		assert draw_document_blur_chain(src.data, 256, dst.data, 114, 102, 0, ops.data, 2,
			1, 25, 23, top, i32(grid.width), i32(grid.height), i32(grid.columns), i32(grid.rows), dst.data) == 1
		p := ((sample[2] - top) * 114 + sample[1] - 23) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[c + 3]) <= 1, 'channel=${c} actual=${dst[p + c]}'
		}
		assert picture_raster_grid(local, root, &layout.ChromiumRasterLayer{composited_contents: true}) == local
	}
}

fn test_fractional_wide_blur_resolves_before_shadow_and_saturation_on_each_tile() {
	// Chromium 157: blur(4.01px) drop-shadow(6px 13px 1px #3456abab)
	// saturate(2). The last two rectangles cross y=255 and y=509
	// with their padded blur and their foreground respectively.
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 2, first: 2, second: f32(int(painting.ColorFilterType.saturate))},
		C.NativeCSSFilterOperation{kind: 1, first: 6, second: 13, third: 1,
			red: f32(52) / 255, green: f32(86) / 255, blue: f32(171) / 255, alpha: f32(171) / 255},
		C.NativeCSSFilterOperation{kind: 0, first: 4.01},
	]
	for sample in [[49, 71, 50, 91, 149, 255], [49, 85, 59, 255, 64, 78],
		[199, 83, 244, 250, 56, 120], [199, 79, 247, 127, 81, 241], [499, 85, 510, 255, 61, 75]] {
		top := sample[0] - 29
		mut dst := []u8{len: 122 * 110 * 4, init: 255}
		assert draw_document_blur_chain(src.data, 256, dst.data, 122, 110, 0, ops.data, 3,
			1, 29, 19, i32(top), 832, 256, 1, 3, dst.data) == 1
		p := ((sample[2] - top) * 122 + sample[1] - 19) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[c + 3]) <= 1, 'top=${top} channel=${c} got=${dst[p + c]}'
		}
	}
}

fn test_full_resolution_blur_passes_its_kernel_bounds_to_the_next_grid() {
	// At (48,199) the second tile sees only the bottom of the rectangle.
	// The first blur reserves 13px but its full-resolution kernel reaches
	// only 12px. Including the spare row shifts the second grid by half a pixel.
	src := split_blur_rectangle()
	ops := [C.NativeCSSFilterOperation{kind: 0, first: 4.01},
		C.NativeCSSFilterOperation{kind: 0, first: 4.001}]
	mut dst := []u8{len: 116 * 104 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 116, 104, 0, ops.data, 2,
		1, 26, 22, 173, 832, 256, 1, 3, dst.data) == 1
	// Chromium's red channel over white at the clipped edge.
	for sample in [[53, 257, 233], [69, 259, 242], [60, 260, 246]] {
		p := ((sample[1] - 173) * 116 + sample[0] - 22) * 4
		assert math.abs(int(dst[p]) - sample[2]) <= 1, 'red=${dst[p]}'
	}
}

fn test_full_resolution_shadow_passes_its_kernel_bounds_to_the_next_grid() {
	// A 4.001px shadow reserves 13px for the blur but only paints 12px.
	// The spare row must not shift the following blur at the tile boundary.
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 4.01},
		C.NativeCSSFilterOperation{kind: 1, first: 2, second: 3, third: 4.001,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: 1},
	]
	mut dst := []u8{len: 122 * 110 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 122, 110, 0, ops.data, 2,
		1, 29, 19, 170, 832, 256, 1, 3, dst.data) == 1
	for sample in [[89, 203], [94, 205], [95, 205]] {
		p := ((255 - 170) * 122 + sample[0] - 19) * 4
		assert math.abs(int(dst[p]) - sample[1]) <= 1, 'red=${dst[p]}'
	}
}

fn test_skipped_resize_resolves_before_shadow_tint_and_composite() {
	// Chromium renders 4 and 4.001 identically. Align their different
	// padding so even a one-level rounding change is visible.
	src := split_blur_rectangle()
	shadow := C.NativeCSSFilterOperation{kind: 1, first: 2, second: 3, third: 4,
		red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: 1}
	near := C.NativeCSSFilterOperation{
		...shadow
		third: 4.001
	}
	mut regular := []u8{len: 94 * 82 * 4}
	mut skipped := []u8{len: 96 * 84 * 4}
	assert draw_document_blur_chain(src.data, 256, regular.data, 94, 82, 0, &shadow, 1,
		1, 15, 33, 34, 832, 256, 1, 3, unsafe { nil }) == 1
	assert draw_document_blur_chain(src.data, 256, skipped.data, 96, 84, 0, &near, 1,
		1, 16, 32, 33, 832, 256, 1, 3, unsafe { nil }) == 1
	for y in 0 .. 82 {
		a := y * 94 * 4
		b := ((y + 1) * 96 + 1) * 4
		assert regular[a..a + 94 * 4] == skipped[b..b + 94 * 4], 'row=${y}'
	}
}

fn test_wide_blur_applies_saturation_to_resampled_shadow_pixels() {
	// The first resize mixes the foreground with the blue shadow. Saturating
	// and clamping each pixel before that mix loses six red levels at the edge.
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 7},
		C.NativeCSSFilterOperation{kind: 2, first: 2.5, second: f32(int(painting.ColorFilterType.saturate))},
		C.NativeCSSFilterOperation{kind: 1, first: -3.25, second: 6.75, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(178) / 255},
	]
	mut dst := []u8{len: 130 * 118 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 130, 118, 0, ops.data, 3,
		1, 33, 15, 16, 832, 256, 1, 3, dst.data) == 1
	// Chromium over white for the split rectangle at (48,49).
	for sample in [[98, 101, 225, 125, 149], [98, 100, 227, 114, 137], [80, 64, 145, 63, 138]] {
		p := ((sample[1] - 16) * 130 + sample[0] - 15) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[c + 2]) <= 1, 'channel=${c} actual=${dst[p + c]}'
		}
		assert dst[p + 3] == 255
	}
}

fn test_wide_blur_resolves_opacity_into_the_next_full_resolution_blur() {
	// The narrow blur takes a byte image. Apply opacity while upsampling the
	// wide blur so the intermediate is rounded once and stays transparent.
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 2},
		C.NativeCSSFilterOperation{kind: 2, first: .6, second: f32(int(painting.ColorFilterType.opacity))},
		C.NativeCSSFilterOperation{kind: 0, first: 7},
		C.NativeCSSFilterOperation{kind: 1, first: 4.5, second: -3.25,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(168) / 255},
	]
	mut dst := []u8{len: 126 * 114 * 4}
	assert draw_document_blur_chain(src.data, 256, dst.data, 126, 114, 0, ops.data, 4,
		1, 31, 17, 18, 832, 256, 1, 3, unsafe { nil }) == 1
	for sample in [[126, 84, 251, 249, 250], [80, 64, 179, 151, 194], [104, 97, 242, 192, 192]] {
		p := ((sample[1] - 18) * 126 + sample[0] - 17) * 4
		for c in 0 .. 3 {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - sample[c + 2]) <= 1, 'channel=${c} actual=${actual}'
		}
	}
}

fn test_intermediate_color_filters_map_the_sample_read_by_the_next_wide_blur() {
	// A 64x52 split rectangle at (48,49) with 30px of filter padding.
	src := split_blur_rectangle()
	for index, kind in [painting.ColorFilterType.brightness, painting.ColorFilterType.opacity] {
		amount := if index == 0 { f32(1.7) } else { f32(.5) }
		ops := [
			C.NativeCSSFilterOperation{kind: 0, first: 5},
			C.NativeCSSFilterOperation{kind: 2, first: amount, second: f32(int(kind))},
			C.NativeCSSFilterOperation{kind: 0, first: 5},
		]
		mut dst := []u8{len: 124 * 112 * 4, init: 255}
		assert draw_document_blur_chain(src.data, 256, dst.data, 124, 112, 0, ops.data, 3,
			1, 30, 18, 19, 832, 256, 1, 3, dst.data) == 1
		// Chromium over white. An intermediate byte surface shifts red by two.
		sample := [[60, 51, 134, 193, 255], [65, 50, 191, 207, 249]][index]
		p := ((sample[1] - 19) * 124 + sample[0] - 18) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[2 + c]) <= 1, '${kind} channel=${c} actual=${dst[p + c]}'
		}
		assert dst[p + 3] == 255
	}
}

fn test_blurred_shadow_preserves_the_source_and_uses_the_shifted_tile_grid() {
	// Split rectangle at (688,199) on the second tile's top edge.
	// The shadow is offset (2,3) and adds 6px of blur support.
	src := split_blur_rectangle()
	before := src.clone()
	ops := [
		C.NativeCSSFilterOperation{kind: 1, first: 2, second: 3, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: 1},
		C.NativeCSSFilterOperation{kind: 0, first: 7},
	]
	mut dst := []u8{len: 124 * 112 * 4}
	assert draw_document_blur_chain(src.data, 256, dst.data, 124, 112, 0, ops.data, 2,
		1, 30, 658, 169, 832, 256, 1, 3, unsafe { nil }) == 1
	assert src == before
	for sample in [[706, 193, 184, 198, 238], [708, 194, 173, 186, 233],
		[700, 255, 140, 158, 212], [704, 256, 150, 165, 214]] {
		p := ((sample[1] - 169) * 124 + sample[0] - 658) * 4
		for c in 0 .. 3 {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - sample[2 + c]) <= 1, 'y=${sample[1]} channel=${c} actual=${actual}'
		}
	}
}

fn test_drop_shadow_floors_signed_offsets_after_scaling() {
	shadow := C.NativeCSSFilterOperation{kind: 1, first: 2.5, second: -2.25, third: 1, alpha: 1}
	x, y := shadow_device_offset(&shadow, 1)
	assert x == 2 && y == -3
	assert document_shadow_padding(&shadow, 1) == 6
	tx, ty := shadow_device_offset(&shadow, 2)
	assert tx == 5 && ty == -5
	assert document_shadow_padding(&shadow, 2) == 11
	assert document_shadow_padding(&C.NativeCSSFilterOperation{first: -1024.5, third: 1}, 1) == -1
}

fn test_drop_shadow_requires_an_isolated_rgba_output() {
	shadow := C.NativeCSSFilterOperation{kind: 1, first: -2.5, second: 1, third: 1, alpha: 1}
	src := split_blur_rectangle()
	mut dst := []u8{len: 86 * 74 * 4, init: 31}
	assert draw_document_blur_chain(src.data, 256, dst.data, 86, 74, 0, &shadow, 1,
		2, 11, 0, 0, 0, 0, 0, 0, dst.data) == 0
	assert draw_document_blur_chain(src.data, 256, dst.data, 86, 74, 1, &shadow, 1,
		2, 11, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 0
	assert dst.all(it == 31)
}

fn test_blur_after_drop_shadow_samples_the_merged_bounds_across_tile_rows() {
	// An asymmetric shadow moves the input center of the 7px blur.
	src := split_blur_rectangle()
	before := src.clone()
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 7},
		C.NativeCSSFilterOperation{kind: 1, first: 2, second: 3, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: 1},
	]
	mut dst := []u8{len: 124 * 112 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 124, 112, 0, ops.data, 2,
		1, 30, 658, 169, 832, 256, 1, 3, dst.data) == 1
	assert src == before
	for sample in [[688, 199, 193, 208, 250], [700, 255, 168, 184, 232],
		[704, 256, 176, 190, 232], [752, 233, 211, 147, 155], [720, 248, 142, 115, 170]] {
		p := ((sample[1] - 169) * 124 + sample[0] - 658) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[c + 2]) <= 1, 'y=${sample[1]} channel=${c} actual=${dst[p + c]}'
		}
		assert dst[p + 3] == 255
	}
}

fn test_blur_after_sharp_drop_shadow_validates_padding_before_touching_output() {
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 3},
		C.NativeCSSFilterOperation{kind: 1, first: 4, second: -3,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: 1},
	]
	mut dst := []u8{len: 90 * 78 * 4, init: 31}
	assert draw_document_blur_chain(src.data, 256, dst.data, 90, 78, 0, ops.data, 2,
		1, 14, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 0
	assert dst.all(it == 31)
	assert draw_document_blur_chain(src.data, 256, dst.data, 90, 78, 0, ops.data, 2,
		1, 13, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 1
	// Chromium over white at the right edge of the translucent half.
	p := ((13 + 34) * 90 + 13 + 64) * 4
	for c, expected in [160, 103, 127] {
		actual := int(dst[p + c]) + 255 - dst[p + 3]
		assert math.abs(actual - expected) <= 1, 'channel=${c} actual=${actual}'
	}
}

fn test_wide_shadow_uses_the_input_requested_by_the_outer_blur_on_each_tile() {
	src := split_blur_rectangle()
	// The first rectangle ends above the second tile, the next starts
	// just before the third. Both shadows cross their tile boundary.
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 2},
		C.NativeCSSFilterOperation{kind: 1, first: 2, second: 3, third: 7,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: 1},
	]
	mut dst := []u8{len: 124 * 112 * 4}
	for sample in [[199, 713, 255, 167, 174, 201], [499, 696, 494, 229, 231, 240]] {
		top := i32(sample[0] - 30)
		assert draw_document_blur_chain(src.data, 256, dst.data, 124, 112, 0, ops.data, 2,
			1, 30, 658, top, 832, 256, 1, 3, unsafe { nil }) == 1
		p := ((sample[2] - top) * 124 + sample[1] - 658) * 4
		for c in 0 .. 3 {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - sample[c + 3]) <= 1, 'y=${sample[2]} channel=${c} actual=${actual}'
		}
	}
}

fn test_zero_padding_shadow_preserves_pitched_source_and_uses_its_alpha() {
	src := [u8(181), 34, 24, 191, 255, 255, 255, 255, 0, 0, 0, 0]
	before := src.clone()
	shadow := C.NativeCSSFilterOperation{kind: 1, first: .5, second: .75,
		red: f32(16) / 255, green: f32(32) / 255, blue: f32(64) / 255, alpha: 1}
	mut dst := []u8{len: 8, init: 31}
	assert draw_document_blur_chain(src.data, 8, dst.data, 1, 2, 0, &shadow, 1,
		1, 0, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 1
	assert src == before
	assert dst[..4] == [u8(184), 40, 36, 239]
	assert dst[4..].all(it == 0)
}

fn test_shadow_blends_the_filtered_foreground_before_rounding() {
	src := split_blur_rectangle()
	before := src.clone()
	ops := [
		C.NativeCSSFilterOperation{kind: 1, first: -3.25, second: 6.75, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(178) / 255},
		C.NativeCSSFilterOperation{kind: 2, first: .6, second: f32(int(painting.ColorFilterType.opacity))},
	]
	mut dst := []u8{len: 88 * 76 * 4}
	assert draw_document_blur_chain(src.data, 256, dst.data, 88, 76, 0, ops.data, 2,
		1, 12, 36, 37, 832, 256, 1, 3, unsafe { nil }) == 1
	assert src == before
	// Chromium over white. Storing the 60% foreground in a byte surface
	// before merging loses two levels along the translucent edge.
	for sample in [[80, 54, 234, 147, 146], [80, 57, 216, 130, 134]] {
		p := ((sample[1] - 37) * 88 + sample[0] - 36) * 4
		for c in 0 .. 3 {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - sample[c + 2]) <= 1, 'y=${sample[1]} channel=${c} actual=${actual}'
		}
	}
}

fn test_translated_shadow_clips_its_draw_before_the_offset_sampler_border() {
	// The first shadow crosses the y=509 tile boundary. Including the
	// sampler border in its draw changes blue from 26 to 28 after contrast.
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 2, first: 1.6, second: f32(int(painting.ColorFilterType.contrast))},
		C.NativeCSSFilterOperation{kind: 1, first: -4, second: 6, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(178) / 255},
		C.NativeCSSFilterOperation{kind: 1, first: 6, second: 13, third: 4.01,
			red: f32(52) / 255, green: f32(86) / 255, blue: f32(171) / 255, alpha: f32(171) / 255},
	]
	mut dst := []u8{len: 140 * 128 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 140, 128, 0, ops.data, 3,
		1, 38, 10, 461, 832, 256, 1, 3, dst.data) == 1
	p := ((518 - 461) * 140 + 95 - 10) * 4
	for c, value in [246, 18, 26] {
		assert math.abs(int(dst[p + c]) - value) <= 1, 'channel=${c} got=${dst[p + c]}'
	}
}

fn test_wide_shadow_uses_the_merged_ink_of_the_preceding_sharp_shadow() {
	src := split_blur_rectangle()
	before := src.clone()
	ops := [
		C.NativeCSSFilterOperation{kind: 1, first: 2.75, second: 4.25, third: 7,
			red: f32(53) / 255, green: f32(114) / 255, blue: f32(176) / 255, alpha: 1},
		C.NativeCSSFilterOperation{kind: 1, first: 4.5, second: -3.25,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(168) / 255},
	]
	mut dst := []u8{len: 122 * 110 * 4}
	assert draw_document_blur_chain(src.data, 256, dst.data, 122, 110, 0, ops.data, 2,
		1, 29, 659, 170, 832, 256, 1, 3, unsafe { nil }) == 1
	assert src == before
	// Chromium over white, including both sides of the tile boundary.
	for sample in [[753, 245, 98, 121, 169], [713, 254, 151, 182, 214],
		[713, 255, 160, 188, 218], [753, 255, 209, 223, 237]] {
		p := ((sample[1] - 170) * 122 + sample[0] - 659) * 4
		for c in 0 .. 3 {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - sample[c + 2]) <= 1, 'y=${sample[1]} channel=${c} actual=${actual}'
		}
	}
}

fn test_opacity_between_shadows_attenuates_both_the_mask_and_foreground() {
	src := [u8(255), 0, 0, 255]
	ops := [
		C.NativeCSSFilterOperation{kind: 1, second: 1, green: 1, alpha: 1},
		C.NativeCSSFilterOperation{kind: 2, first: .5, second: f32(int(painting.ColorFilterType.opacity))},
		C.NativeCSSFilterOperation{kind: 1, first: 1, blue: 1, alpha: 1},
	]
	mut dst := []u8{len: 5 * 5 * 4}
	assert draw_document_blur_chain(src.data, 4, dst.data, 5, 5, 0, ops.data, 3,
		1, 2, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 1
	assert dst[48..56] == [u8(128), 0, 0, 128, 0, 0, 128, 128]
	assert dst[68..76] == [u8(0), 128, 0, 128, 0, 128, 0, 128]
}

fn test_multiple_shadows_reject_incorrect_padding_and_inner_backdrop_before_drawing() {
	src := split_blur_rectangle()
	mut dst := []u8{len: 74 * 62 * 4, init: 31}
	ops := [
		C.NativeCSSFilterOperation{kind: 0, first: 1},
		C.NativeCSSFilterOperation{kind: 1, second: 1, green: 1, alpha: 1},
		C.NativeCSSFilterOperation{kind: 1, first: 1, blue: 1, alpha: 1},
	]
	// Only an outer blur may resolve onto the document. A blur between
	// two shadows must keep the page out of the next shadow's mask.
	mixed := [ops[1], ops[0], ops[2]]
	assert draw_document_blur_chain(src.data, 256, dst.data, 74, 62, 0, mixed.data, 3,
		1, 5, 0, 0, 0, 0, 0, 0, dst.data) == 0
	assert draw_document_blur_chain(src.data, 256, dst.data, 74, 62, 0, &ops[1], 2,
		1, 5, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 0
	assert dst.all(it == 31)
}

fn test_wide_inner_shadow_uses_separate_grids_for_foreground_and_mask() {
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 1, first: -3.25, second: 6.75, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(178) / 255},
		C.NativeCSSFilterOperation{kind: 1, first: 2.75, second: 4.25, third: 7,
			red: f32(53) / 255, green: f32(114) / 255, blue: f32(176) / 255, alpha: 1},
	]
	mut dst := []u8{len: 138 * 126 * 4}
	// Chromium samples near opposite edges of the second and third tiles.
	for sample in [[199, 741, 260, 178, 191, 214], [499, 715, 498, 200, 214, 232]] {
		top := i32(sample[0] - 37)
		assert draw_document_blur_chain(src.data, 256, dst.data, 138, 126, 0, ops.data, 2,
			1, 37, 651, top, 832, 256, 1, 3, unsafe { nil }) == 1
		p := ((sample[2] - top) * 138 + sample[1] - 651) * 4
		for c in 0 .. 3 {
			actual := int(dst[p + c]) + 255 - dst[p + 3]
			assert math.abs(actual - sample[c + 3]) <= 1, 'y=${sample[2]} channel=${c} actual=${actual}'
		}
	}
}

fn test_wide_shadow_fanout_is_bounded_before_drawing() {
	src := split_blur_rectangle()
	wide := C.NativeCSSFilterOperation{kind: 1, third: 5, red: 1, alpha: 1}
	ops := [wide, wide, wide, wide, wide]
	mut dst := []u8{len: 214 * 202 * 4, init: 31}
	assert draw_document_blur_chain(src.data, 256, dst.data, 214, 202, 0, ops.data, 5,
		1, 75, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 0
	assert dst.all(it == 31)
}

fn test_blur_input_replayed_by_shadows_counts_toward_the_work_limit() {
	src := split_blur_rectangle()
	sharp := C.NativeCSSFilterOperation{kind: 1, first: 2, red: 1, alpha: 1}
	ops := [sharp, sharp, sharp, sharp, C.NativeCSSFilterOperation{kind: 0, first: 1}]
	mut dst := []u8{len: 86 * 74 * 4, init: 31}
	assert draw_document_blur_chain(src.data, 256, dst.data, 86, 74, 0, ops.data, 5,
		1, 11, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 0
	assert dst.all(it == 31)
}

fn test_blurred_shadow_keeps_the_other_branch_when_only_one_hits_the_tile() {
	// A 24px square and its blue shadow land two tile rows apart.
	// The final green shadow must still see both in its input.
	mut src := []u8{len: 24 * 24 * 4}
	for i in 0 .. 24 * 24 {
		src[4 * i] = 255
		src[4 * i + 3] = 255
	}
	ops := [
		C.NativeCSSFilterOperation{kind: 1, first: 40, green: 1, alpha: 1},
		C.NativeCSSFilterOperation{kind: 1, second: 80, blue: 1, alpha: 1},
		C.NativeCSSFilterOperation{kind: 0, first: 5},
	]
	mut dst := []u8{len: 294 * 294 * 4}
	assert draw_document_blur_chain(src.data, 96, dst.data, 294, 294, 0, ops.data, 3,
		1, 135, 0, -40, 320, 42, 1, 7, unsafe { nil }) == 1
	for sample in [[147, 147, 0], [147, 227, 2], [187, 147, 1], [187, 227, 1]] {
		p := (sample[1] * 294 + sample[0]) * 4
		assert dst[p + 3] > 230
		assert dst[p + sample[2]] == dst[p + 3]
	}
}

fn test_blur_between_shadows_softens_the_first_copy_before_the_second_merge() {
	src := [u8(255), 0, 0, 255]
	ops := [
		C.NativeCSSFilterOperation{kind: 1, second: 1, green: 1, alpha: 1},
		C.NativeCSSFilterOperation{kind: 0, first: 1},
		C.NativeCSSFilterOperation{kind: 1, first: 1, blue: 1, alpha: 1},
	]
	mut dst := []u8{len: 11 * 11 * 4}
	assert draw_document_blur_chain(src.data, 4, dst.data, 11, 11, 0, ops.data, 3,
		1, 5, 0, 0, 0, 0, 0, 0, unsafe { nil }) == 1
	// The 1px Gaussian contributes 41 red and 25 blue at the origin.
	// The green shadow uses their combined alpha and sits behind them.
	for sample in [[5, 41, 30, 25, 95], [6, 25, 55, 15, 95]] {
		p := (sample[0] * 11 + 5) * 4
		for c in 0 .. 4 {
			assert math.abs(int(dst[p + c]) - sample[c + 1]) <= 1, 'row=${sample[0]} channel=${c} value=${dst[p + c]}'
		}
	}
}

fn test_shadow_and_foreground_interpolate_cropped_blur_edges_in_tile_space() {
	// Chromium samples a split 64x52 rectangle at (48,499). The upper tile
	// ends at 510. An upward shadow needs pixels below the foreground's
	// cutoff, so only the foreground sees a subset of their shared input.
	src := split_blur_rectangle()
	before := src.clone()
	ops := [
		C.NativeCSSFilterOperation{kind: 2, first: 1.35, second: f32(int(painting.ColorFilterType.saturate))},
		C.NativeCSSFilterOperation{kind: 1, first: 4.5, second: -3.25,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(168) / 255},
		C.NativeCSSFilterOperation{kind: 0, first: 2},
	]
	for top in [49, 499] {
		mut dst := []u8{len: 84 * 72 * 4, init: 255}
		assert draw_document_blur_chain(src.data, 256, dst.data, 84, 72, 0, ops.data, 3,
			1, 10, 38, i32(top - 10), 832, 256, 1, 3, dst.data) == 1
		// At (96, top+1) the red channels differ by two levels after
		// saturation. Using the same kernel on both tiles loses this detail.
		p := (11 * 84 + 58) * 4
		expected := if top == 49 { [234, 82, 92] } else { [232, 83, 92] }
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - expected[c]) <= 1, 'top=${top} channel=${c} actual=${dst[p + c]}'
		}
	}
	// The interior seam between blue and red still uses regular bilinear
	// sampling. Expanding every tap separately shifts the red channel.
	inner := [ops[0], ops[1], C.NativeCSSFilterOperation{kind: 0, first: 1.5}]
	mut dst := []u8{len: 82 * 70 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 82, 70, 0, inner.data, 3,
		1, 9, 39, 490, 832, 256, 1, 3, dst.data) == 1
	p := (13 * 82 + 38) * 4
	for c, expected in [25, 89, 255] {
		assert math.abs(int(dst[p + c]) - expected) <= 1
	}
	// At (106,499) the horizontal tap also touches the top edge of the
	// subset. Ignoring that edge rounds alpha up before the vertical blur.
	corner := [ops[1], C.NativeCSSFilterOperation{kind: 0, first: 2.5}]
	mut edge := []u8{len: 88 * 76 * 4}
	assert draw_document_blur_chain(src.data, 256, edge.data, 88, 76, 0, corner.data, 2,
		1, 12, 36, 487, 832, 256, 1, 3, unsafe { nil }) == 1
	q := (12 * 88 + 70) * 4
	for c, expected in [192, 112, 124] {
		over_white := int(edge[q + c]) + 255 - edge[q + 3]
		assert math.abs(over_white - expected) <= 1, 'channel=${c} actual=${over_white}'
	}
	assert src == before
}

fn test_contrast_after_a_shadow_preserves_cropped_blur_edge_rounding() {
	// Chromium at (81,500), (81,549) and (49,550) on the split rectangle
	// at (48,499). Contrast amplifies an extra byte in the cropped blur.
	src := split_blur_rectangle()
	for i, sigma in [f32(1.25), 1.5] {
		ops := [
			C.NativeCSSFilterOperation{kind: 2, first: 1.6, second: f32(int(painting.ColorFilterType.contrast))},
			C.NativeCSSFilterOperation{kind: 1, first: -3.25, second: 6.75, third: 2,
				red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(178) / 255},
			C.NativeCSSFilterOperation{kind: 0, first: sigma},
		]
		pad := 16 + i
		w, h := 64 + 2 * pad, 52 + 2 * pad
		mut dst := []u8{len: w * h * 4, init: 255}
		assert draw_document_blur_chain(src.data, 256, dst.data, i32(w), i32(h), 0, ops.data, 3,
			1, i32(pad), i32(48 - pad), i32(499 - pad), 832, 256, 1, 3, dst.data) == 1
		for sample in [[0, 33, 1, 94], [0, 33, 50, 71], [1, 1, 51, 237]] {
			if sample[0] != i { continue }
			p := ((pad + sample[2]) * w + pad + sample[1]) * 4
			assert math.abs(int(dst[p + 2]) - sample[3]) <= 1, 'sigma=${sigma} blue=${dst[p + 2]}'
		}
	}
}

fn test_wide_blur_filters_the_first_interpolated_sample_before_rounding() {
	// Chromium 157, a 63x39 rectangle at (369,55) on #fea. The first
	// resize mixes opaque blue and translucent red at the split.
	mut src := []u8{len: 63 * 39 * 4}
	for i in 0 .. 63 * 39 {
		rgba := if i % 63 < 31 { [u8(35), 91, 240, 255]! } else { [u8(181), 34, 24, 191]! }
		for c, value in rgba {
			src[4 * i + c] = value
		}
	}
	before := src.clone()
	saturate := C.NativeCSSFilterOperation{kind: 2, first: 2, second: f32(int(painting.ColorFilterType.saturate))}
	blur := C.NativeCSSFilterOperation{kind: 0, first: 7}
	opacity := C.NativeCSSFilterOperation{kind: 2, first: .78, second: f32(int(painting.ColorFilterType.opacity))}
	contrast := C.NativeCSSFilterOperation{kind: 2, first: 1.6, second: f32(int(painting.ColorFilterType.contrast))}
	shadow := C.NativeCSSFilterOperation{kind: 1, first: 3, second: 4,
		red: f32(34) / 255, green: f32(102) / 255, blue: f32(51) / 255, alpha: f32(85) / 255}
	// A prefiltered byte source loses four blue levels at the seam
	// and two red levels at the top edge in both opacity cases.
	chains := [[saturate, blur, contrast], [saturate, blur, opacity],
		[saturate, shadow, blur, opacity]]
	bg := [u8(255), 238, 170, 255]!
	for case_id, sample in [[21, 401, 66, 203, 51, 195], [21, 396, 51, 218, 203, 188],
		[25, 395, 50, 215, 205, 187]] {
		ops := chains[case_id]
		pad := sample[0]
		w, h := 63 + 2 * pad, 39 + 2 * pad
		mut dst := []u8{len: w * h * 4, init: bg[index % 4]}
		assert draw_document_blur_chain(src.data, 252, dst.data, i32(w), i32(h), 0,
			ops.data, i32(ops.len), 1, i32(pad), i32(369 - pad), i32(55 - pad),
			832, 256, 1, 3, dst.data) == 1
		p := ((sample[2] - 55 + pad) * w + sample[1] - 369 + pad) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[c + 3]) <= 1, 'case=${case_id} channel=${c} got=${dst[p + c]}'
		}
	}
	assert src == before
}

fn test_nearly_integral_blur_grid_keeps_the_translated_shadow_aligned() {
	// Chromium 157, a 90x56 split rectangle at (675,347) on #fea.
	// An extra texel on either edge of the reduced grid shifts the
	// shadow and lowers green from 158 to 154 just outside the ink.
	check_split_blur_shadow(675, 347, 90, 56, 15, 56, 178,
		[[672, 374, 154, 158, 202], [672, 375, 153, 157, 201], [673, 375, 149, 154, 204]])
}

fn test_fractional_resize_after_halving_preserves_shadow_and_foreground_colors() {
	// Chromium 157, opacity and contrast before the two-step blur.
	check_split_blur_shadow(369, 343, 63, 65, 12.03125, 48, 178,
		[[411, 343, 228, 163, 129], [385, 344, 155, 158, 201]])
	check_split_blur_shadow(671, 343, 99, 65, 12.03125, 48, 0,
		[[725, 343, 231, 177, 149], [714, 344, 187, 173, 188]])
}

fn test_reduced_blur_maps_the_destination_frame_before_recentering() {
	// Chromium 157. With two half-size passes, cancelling the frame
	// lowers red from 253 to 251 outside the translated shadow.
	check_split_blur_shadow(68, 56, 25, 39, 31.0625, 105, 178,
		[[45, 14, 253, 236, 171], [47, 14, 253, 236, 171]])
	// A transparent shadow isolates the opposite edge after one halving.
	check_split_blur_shadow(68, 199, 25, 52, 13.28125, 51, 0,
		[[106, 188, 253, 233, 167], [105, 197, 253, 229, 164]])
}

fn test_wide_blur_samples_shared_ink_on_both_sides_of_tile_crops() {
	// Chromium 157. The second tile cuts the first rectangle at the
	// top and the second at the bottom. Replacing the adjacent shared
	// texel with transparent black changes these channels by two levels.
	check_split_blur_shadow(369, 199, 63, 52, 15, 56, 178,
		[[382, 255, 170, 167, 184], [405, 255, 198, 161, 151]])
	check_split_blur_shadow(68, 486, 25, 78, 14, 53, 0,
		[[81, 508, 212, 168, 165]])
}

fn test_fractional_resize_preserves_the_shared_shadow_crop_origin() {
	// Chromium 157. At the first tile boundary the foreground starts
	// 12 pixels below the mask input. Rebasing it lowers green to 208.
	check_split_blur_shadow(369, 199, 63, 52, 7.359375, 34, 178,
		[[375, 261, 223, 211, 171], [398, 255, 181, 167, 163], [406, 255, 209, 171, 144]])
	// At the next boundary the source itself limits the offset to six.
	// A transparent shadow isolates the rounding of the foreground.
	check_split_blur_shadow(671, 486, 99, 78, 5.046875, 27, 0,
		[[720, 562, 209, 161, 163], [720, 567, 238, 207, 167], [719, 564, 211, 181, 172]])
}

fn test_wide_shadow_merge_preserves_coverage_at_the_viewport_edges() {
	// Chromium 157 at 800x600. Contrast after the merge amplifies
	// half-byte rounding on the first visible row and column.
	check_split_blur_shadow(369, 56, 63, 39, 50.125, 162, 178,
		[[448, 0, 249, 233, 168], [451, 0, 250, 232, 169], [454, 0, 250, 232, 169]])
	check_split_blur_shadow(68, 343, 25, 65, 48.125, 156, 0,
		[[0, 354, 253, 236, 170], [0, 364, 251, 235, 169], [0, 386, 251, 235, 169]])
}

fn test_shadow_merge_snaps_fractional_blur_edges_before_sampling() {
	// Chromium 157 at 800x600. A transparent shadow isolates the
	// foreground, then a visible shadow exercises the translated mask.
	check_split_blur_shadow(219, 56, 42, 39, 40.7734375, 134, 0,
		[[301, 50, 255, 233, 168], [196, 70, 246, 228, 171], [196, 80, 246, 228, 171]])
	check_split_blur_shadow(219, 199, 42, 52, 12.6015625, 49, 178,
		[[217, 195, 216, 206, 180], [240, 231, 144, 98, 152], [217, 241, 162, 160, 187]])
}

fn check_split_blur_shadow(x int, y int, w int, h int, sigma f32, pad int, alpha int, samples [][]int) {
	mut src := []u8{len: w * h * 4}
	for i in 0 .. w * h {
		rgba := if i % w < w / 2 { [u8(35), 91, 240, 255]! } else { [u8(181), 34, 24, 191]! }
		for c, value in rgba {
			src[4 * i + c] = value
		}
	}
	contrast := f32(int(painting.ColorFilterType.contrast))
	ops := [
		C.NativeCSSFilterOperation{kind: 2, first: 1.6, second: contrast},
		C.NativeCSSFilterOperation{kind: 1, first: -4, second: 5, third: 2,
			red: f32(39) / 255, green: f32(54) / 255, blue: f32(120) / 255, alpha: f32(alpha) / 255},
		C.NativeCSSFilterOperation{kind: 0, first: sigma},
		C.NativeCSSFilterOperation{kind: 2, first: 1.4, second: contrast},
		C.NativeCSSFilterOperation{kind: 2, first: .6, second: f32(int(painting.ColorFilterType.opacity))},
	]
	bg := [u8(255), 238, 170, 255]!
	width, height := w + 2 * pad, h + 2 * pad
	mut dst := []u8{len: width * height * 4, init: bg[index % 4]}
	assert draw_document_blur_chain(src.data, i32(w * 4), dst.data, i32(width), i32(height), 0,
		ops.data, i32(ops.len), 1, i32(pad), i32(x - pad), i32(y - pad), 832, 256, 1, 3, dst.data) == 1
	for sample in samples {
		p := ((sample[1] - y + pad) * width + sample[0] - x + pad) * 4
		for c in 0 .. 3 {
			assert math.abs(int(dst[p + c]) - sample[c + 2]) <= 1
		}
	}
}

fn test_color_filter_before_blur_resolves_the_shadow_input_before_sampling() {
	// contrast(1.3) blur(1.5px) drop-shadow(0 10px 2px #0369) saturate(2)
	// The contrast pass resolves the input even where the two branches
	// of the shadow request different extents across the tile boundary.
	src := split_blur_rectangle()
	ops := [
		C.NativeCSSFilterOperation{kind: 2, first: 2, second: f32(int(painting.ColorFilterType.saturate))},
		C.NativeCSSFilterOperation{kind: 1, second: 10, third: 2, green: .2, blue: .4, alpha: .6},
		C.NativeCSSFilterOperation{kind: 0, first: 1.5},
		C.NativeCSSFilterOperation{kind: 2, first: 1.3, second: f32(int(painting.ColorFilterType.contrast))},
	]
	mut dst := []u8{len: 106 * 94 * 4, init: 255}
	assert draw_document_blur_chain(src.data, 256, dst.data, 106, 94, 0, ops.data, 4,
		1, 21, 27, 478, 832, 256, 1, 3, dst.data) == 1
	// Chromium at (88,553), two rows below the translucent red half.
	p := (75 * 106 + 61) * 4
	for c, expected in [136, 161, 205] {
		assert math.abs(int(dst[p + c]) - expected) <= 1
	}
}

fn test_shadow_subset_requires_ink_beyond_the_requested_kernel_support() {
	output := BlurBounds{0, 0, 256, 256}
	other := output.offset(-4, 4).expand(1)
	assert !BlurBounds{10, 210, 74, 262}.is_subset_request(output, other, 6)
	assert BlurBounds{10, 211, 74, 263}.is_subset_request(output, other, 6)
	assert !BlurBounds{10, -7, 74, 45}.is_subset_request(output, other, 6)
	assert BlurBounds{-7, 10, 45, 74}.is_subset_request(output, other, 6)
	assert !BlurBounds{211, 10, 263, 74}.is_subset_request(output, other, 6)
}
