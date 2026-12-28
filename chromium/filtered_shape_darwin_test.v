// vtest build: macos
module main

import gg
import math
import os
import painting

#include "@VMODROOT/chromium/filtered_shape_test.h"

fn C.vox_test_begin_filtered_shape(pixels &u8) voidptr
fn C.vox_test_end_filtered_shape(target voidptr) i32

struct FilteredShapeTestEnvironment {
	delay ?string
	scale ?string
}

fn filtered_shape_test_scale() FilteredShapeTestEnvironment {
	previous := FilteredShapeTestEnvironment{
		delay: os.getenv_opt('LADYBIRD_SCREENSHOT_DELAY_SECONDS')
		scale: os.getenv_opt('LADYBIRD_SCREENSHOT_SCALE')
	}
	os.setenv('LADYBIRD_SCREENSHOT_DELAY_SECONDS', '0', true)
	os.setenv('LADYBIRD_SCREENSHOT_SCALE', '1', true)
	return previous
}

fn (previous FilteredShapeTestEnvironment) restore() {
	if value := previous.delay {
		os.setenv('LADYBIRD_SCREENSHOT_DELAY_SECONDS', value, true)
	} else {
		os.unsetenv('LADYBIRD_SCREENSHOT_DELAY_SECONDS')
	}
	if value := previous.scale {
		os.setenv('LADYBIRD_SCREENSHOT_SCALE', value, true)
	} else {
		os.unsetenv('LADYBIRD_SCREENSHOT_SCALE')
	}
}

fn filtered_border_pixels(opacity f32, nested bool, background bool) []u8 {
	mut pixels := []u8{len: 16 * 16 * 4, init: 255}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_css_filter_layer(16, 16)
	C.native_add_css_filter_operation(2, opacity, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
	if nested {
		C.native_begin_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(2, 1, f32(int(painting.ColorFilterType.brightness)), 0, gg.Color{})
	}
	if background {
		rect := [f32(0), 0, 16, 16, 2, 2, 2, 2, 2, 2, 2, 2]!
		C.native_set_rounded_rect_underlay(&rect[0], gg.rgba(255, 0, 0, 128))
	}
	C.native_draw_rounded_rect_srgb(.5, .5, 15, 15, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(0, 0, 0, 255), 0, 1, 1)
	if background {
		C.native_set_rounded_rect_underlay(unsafe { nil }, gg.Color{})
	}
	if nested {
		C.native_end_css_filter_layer()
	}
	C.native_end_css_filter_layer()
	assert C.vox_test_end_filtered_shape(target) == 1
	return pixels
}

fn test_css_filter_preserves_rounded_border_coverage_and_applies_opacity_once() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	// Chromium's one-pixel black border with a two-pixel outer radius.
	full := filtered_border_pixels(1, false, false)
	half := filtered_border_pixels(.5, true, false)
	for i in [0, 15, 240, 255] {
		assert full[i * 4] in [u8(157), 158, 159]
		assert half[i * 4] in [u8(206), 207, 208]
	}
	assert full[8 * 4] == 0
	assert half[8 * 4] in [u8(127), 128]
	assert full[136 * 4] == 255 && half[136 * 4] == 255

	// A combined background and border must both reach the filter input.
	filled := filtered_border_pixels(1, false, true)
	assert filled[136 * 4] == 255
	assert filled[136 * 4 + 1] in [u8(127), 128]
	assert filled[136 * 4 + 2] == filled[136 * 4 + 1]
	assert filled[8 * 4] == 0
}

fn test_chromium_blur_keeps_nested_opacity_and_preserves_the_fallback_input() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	for operations in 1 .. 4 {
		mut pixels := []u8{len: 16 * 16 * 4, init: 255}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(2, .5, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
		C.native_begin_spatial_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
		if operations >= 2 {
			C.native_add_css_filter_operation(2, 1, f32(int(painting.ColorFilterType.brightness)), 0, gg.Color{})
		}
		if operations == 3 {
			// A negative radius leaves the original chain for Core Image.
			C.native_add_css_filter_operation(0, -1, 0, 0, gg.Color{})
		}
		C.native_draw_rounded_rect_srgb(4, 2, 6, 8, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
		if operations == 3 {
			assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 0
			C.native_end_css_filter_layer()
		} else {
			assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
		}
		assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 0
		C.native_end_css_filter_layer()
		assert C.vox_test_end_filtered_shape(target) == 1
		center := (5 * 16 + 6) * 4
		assert pixels[center] == 255
		assert pixels[center + 1] >= 126 && pixels[center + 1] <= 131
		assert pixels[(15 * 16 + 6) * 4 + 1] == 255
		if operations < 3 {
			// The cropped image retains its original offset. The outer layer
			// halves the blurred edge's 179/255 coverage exactly once.
			edge := (5 * 16 + 4) * 4
			assert pixels[edge + 1] in [u8(165), 166, 167]
			assert pixels[edge + 1] == pixels[edge + 2]
		}
	}
}

fn test_chromium_identity_blur_preserves_the_sampling_grid_and_shadow_offset() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	for shadow in [false, true] {
		mut baseline := []u8{}
		for sigma in [f32(0), .01, .03, .031] {
			mut pixels := []u8{len: 16 * 16 * 4, init: 255}
			target := C.vox_test_begin_filtered_shape(pixels.data)
			assert target != unsafe { nil }
			C.native_begin_css_filter_layer(16, 16)
			C.native_add_css_filter_operation(0, 5, 0, 0, gg.Color{})
			if shadow {
				C.native_add_css_filter_operation(1, 4.5, -3.25, sigma, gg.rgba(39, 54, 120, 168))
			} else {
				if sigma != 0 {
					C.native_add_css_filter_operation(0, sigma, 0, 0, gg.Color{})
				}
				C.native_add_css_filter_operation(0, 7, 0, 0, gg.Color{})
			}
			C.native_draw_rounded_rect_srgb(2, 2, 12, 12, 0, 0, 0, 0, 0, 0, 0, 0,
				1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(35, 91, 240, 255), 1, 0, 1)
			assert C.native_try_end_chromium_blur(0, 0, 832, 256, 1, 3) == 1
			assert C.vox_test_end_filtered_shape(target) == 1
			if sigma == 0 {
				baseline = pixels.clone()
			} else {
				assert (pixels == baseline) == (sigma <= f32(.03))
			}
		}
	}
}

fn test_chromium_wide_blur_uses_ink_bounds_when_the_canvas_crops_the_filter() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4, init: 255}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_spatial_css_filter_layer(16, 16)
	C.native_add_css_filter_operation(0, 16, 0, 0, gg.Color{})
	C.native_draw_rounded_rect_srgb(0, 1, 12, 14, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
	assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
	assert C.vox_test_end_filtered_shape(target) == 1
	// Chromium gives 25/255 coverage at the center and 23/255 on
	// both edges, even when the left edge meets the viewport.
	for x in [0, 6, 11] {
		p := (8 * 16 + x) * 4
		assert pixels[p] == 255
		assert pixels[p + 1] == pixels[p + 2]
		if x == 6 {
			assert pixels[p + 1] in [u8(229), 230, 231]
		} else {
			assert pixels[p + 1] in [u8(231), 232, 233]
		}
	}
}

fn test_chromium_blur_chains_follow_css_order_and_clamp_before_mixing_colors() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	// From Chromium, one pixel to the left of a red/blue split. Brightness
	// applied first clamps each primary. Applied last, it doubles the mix.
	expected := [[179, 0, 76], [255, 0, 152], [165, 255, 217], [146, 191, 172]]
	brightness := f32(int(painting.ColorFilterType.brightness))
	invert := f32(int(painting.ColorFilterType.invert))
	opacity := f32(int(painting.ColorFilterType.opacity))
	for index, rgb in expected {
		mut pixels := []u8{len: 16 * 16 * 4, init: 255}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_css_filter_layer(16, 16)
		// GfxFilter lists the outermost operation first.
		if index == 1 {
			C.native_add_css_filter_operation(2, 2, brightness, 0, gg.Color{})
		} else if index == 2 {
			C.native_add_css_filter_operation(2, 1, invert, 0, gg.Color{})
		} else if index == 3 {
			C.native_add_css_filter_operation(2, .5, opacity, 0, gg.Color{})
			C.native_add_css_filter_operation(2, .5, brightness, 0, gg.Color{})
			C.native_add_css_filter_operation(2, 1, invert, 0, gg.Color{})
		}
		C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
		if index in [0, 2] {
			C.native_add_css_filter_operation(2, if index == 0 { f32(2) } else { f32(.5) },
				brightness, 0, gg.Color{})
		}
		for i, color in [gg.rgba(255, 0, 0, 255), gg.rgba(0, 0, 255, 255)] {
			C.native_draw_rounded_rect_srgb(f32(i * 8), 0, 8, 16, 0, 0, 0, 0, 0, 0, 0, 0,
				1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, color, 1, 0, 1)
		}
		assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
		assert C.vox_test_end_filtered_shape(target) == 1
		for c, value in rgb {
			actual := int(pixels[(8 * 16 + 7) * 4 + c])
			assert math.abs(actual - value) <= 1, 'case=${index} channel=${c} actual=${actual}'
		}
	}
}

fn test_blur_color_filters_preserve_bgra_and_reject_invalid_chains_before_writing() {
	gray := C.NativeCSSFilterOperation{
		kind: 2
		first: 1
		second: f32(int(painting.ColorFilterType.grayscale))
	}
	// Premultiplied half-opaque red and transparent black in BGRA.
	mut pixels := [u8(0), 0, 128, 128, 0, 0, 0, 0]
	invalid := [C.NativeCSSFilterOperation{kind: 1}, gray]
	assert apply_blur_colors(pixels.data, 2, 1, 1, invalid.data, 2) == 0
	assert pixels == [u8(0), 0, 128, 128, 0, 0, 0, 0]
	assert apply_blur_colors(pixels.data, 2, 1, 1, &gray, 1) == 1
	assert pixels == [u8(27), 27, 27, 128, 0, 0, 0, 0]
}

fn test_chromium_repeated_blurs_resolve_each_color_stage_in_css_order() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	// Chromium samples just left of a red/blue split on a 16px square.
	// Each blur is 1px. The color filters must stay on their side of it.
	expected := [[164, 0, 91], [217, 0, 145], [214, 255, 232], [157, 0, 98]]
	brightness := f32(int(painting.ColorFilterType.brightness))
	for index, rgb in expected {
		mut pixels := []u8{len: 16 * 16 * 4, init: 255}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_css_filter_layer(16, 16)
		if index == 2 {
			C.native_add_css_filter_operation(2, .5, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
		}
		C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
		if index == 1 {
			C.native_add_css_filter_operation(2, 2, brightness, 0, gg.Color{})
		} else if index == 2 {
			C.native_add_css_filter_operation(2, 1, f32(int(painting.ColorFilterType.invert)), 0, gg.Color{})
		} else if index == 3 {
			C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
		}
		C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
		if index == 2 {
			C.native_add_css_filter_operation(2, .5, brightness, 0, gg.Color{})
		}
		for i, color in [gg.rgba(255, 0, 0, 255), gg.rgba(0, 0, 255, 255)] {
			C.native_draw_rounded_rect_srgb(f32(i * 8), 0, 8, 16, 0, 0, 0, 0, 0, 0, 0, 0,
				1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, color, 1, 0, 1)
		}
		assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
		assert C.vox_test_end_filtered_shape(target) == 1
		for c, value in rgb {
			actual := int(pixels[(8 * 16 + 7) * 4 + c])
			assert math.abs(actual - value) <= 1, 'case=${index} channel=${c} actual=${actual}'
		}
	}
}

fn test_repeated_blurs_sample_the_first_blur_beyond_the_canvas_edge() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4, init: 255}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_css_filter_layer(16, 16)
	C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
	C.native_add_css_filter_operation(0, .5, 0, 0, gg.Color{})
	C.native_draw_rounded_rect_srgb(0, 0, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(0, 0, 0, 255), 1, 0, 1)
	assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
	assert C.vox_test_end_filtered_shape(target) == 1
	// Chromium's first four pixels from the left at mid-height.
	for x, gray in [81, 20, 2, 0] {
		assert math.abs(int(pixels[(8 * 16 + x) * 4]) - gray) <= 1
	}
}

fn test_stacked_chromium_blurs_composite_under_the_parent_clip() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_font_compositing_layer(16, 16)
	C.native_draw_rounded_rect_srgb(0, 0, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 255, 255, 255), 1, 0, 1)
	C.native_begin_clip()
	C.native_add_corner_rounded_clip(0, 0, 8, 16, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16)
	for _ in 0 .. 8 {
		C.native_begin_spatial_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(0, 5, 0, 0, gg.Color{})
		C.native_add_css_filter_operation(0, 7, 0, 0, gg.Color{})
		C.native_draw_rounded_rect_srgb(2, 2, 12, 12, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(0, 0, 0, 255), 1, 0, 1)
		assert C.native_try_end_chromium_blur(0, 0, 832, 256, 1, 3) == 1
	}
	C.native_end_clip()
	C.native_end_font_compositing_layer()
	assert C.vox_test_end_filtered_shape(target) == 1
	// Chromium over white. The two samples near the top and bottom
	// resolve to 42 if each blurred source is rounded before blending.
	for sample in [[0, 0, 81], [6, 1, 44], [7, 7, 25], [6, 14, 44], [8, 7, 255]] {
		p := (sample[1] * 16 + sample[0]) * 4
		assert math.abs(int(pixels[p]) - sample[2]) <= 1, 'x=${sample[0]} y=${sample[1]} actual=${pixels[p]}'
		assert pixels[p + 3] == 255
	}
}

fn test_wide_blur_applies_opacity_before_rounding_and_compositing() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_font_compositing_layer(16, 16)
	C.native_draw_rounded_rect_srgb(0, 0, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 255, 255, 255), 1, 0, 1)
	for _ in 0 .. 8 {
		C.native_begin_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(2, .5, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
		C.native_add_css_filter_operation(0, 7, 0, 0, gg.Color{})
		C.native_draw_rounded_rect_srgb(2, 2, 12, 12, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(0, 0, 0, 255), 1, 0, 1)
		assert C.native_try_end_chromium_blur(0, 0, 832, 256, 1, 3) == 1
	}
	C.native_end_font_compositing_layer()
	assert C.vox_test_end_filtered_shape(target) == 1
	// Chromium's blur(7px) opacity(.5) over white. Rounding before
	// applying opacity loses two levels at each of these locations.
	for sample in [[1, 0, 130], [9, 2, 78], [5, 5, 63], [4, 13, 86]] {
		p := (sample[1] * 16 + sample[0]) * 4
		assert math.abs(int(pixels[p]) - sample[2]) <= 1
		assert pixels[p + 3] == 255
	}
}

fn test_chromium_trailing_opacity_blends_short_blurs_and_shadows_before_rounding() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	for shadow in [false, true] {
		mut pixels := []u8{len: 16 * 16 * 4}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_font_compositing_layer(16, 16)
		C.native_draw_rounded_rect_srgb(0, 0, 16, 16, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(216, 225, 236, 255), 1, 0, 1)
		for _ in 0 .. 4 {
			C.native_begin_css_filter_layer(16, 16)
			C.native_add_css_filter_operation(2, .37, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
			if shadow {
				C.native_add_css_filter_operation(1, 2, 3, 2, gg.rgba(39, 54, 120, 168))
			} else {
				C.native_add_css_filter_operation(0, 2, 0, 0, gg.Color{})
			}
			C.native_draw_rounded_rect_srgb(2, 2, 12, 12, 0, 0, 0, 0, 0, 0, 0, 0,
				1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(35, 91, 240, 255), 1, 0, 1)
			assert C.native_try_end_chromium_blur(0, 0, 832, 256, 1, 3) == 1
		}
		C.native_end_font_compositing_layer()
		assert C.vox_test_end_filtered_shape(target) == 1
		// Chromium's right edge. Rounding each layer before the blend can
		// shift a channel by four levels after these four draws.
		expected := if shadow { [[204, 213, 228], [134, 146, 183]] } else { [[183, 200, 236], [165, 187, 236]] }
		for i, y in [2, 9] {
			p := (y * 16 + 15) * 4
			for c in 0 .. 3 {
				assert math.abs(int(pixels[p + c]) - expected[i][c]) <= 1, 'shadow=${shadow} y=${y} channel=${c} actual=${pixels[p + c]}'
			}
			assert pixels[p + 3] == 255
		}
	}
}

fn test_chromium_drop_shadow_offsets_the_blurred_alpha_behind_the_source() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4, init: 255}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_spatial_css_filter_layer(16, 16)
	C.native_add_css_filter_operation(1, 4, 3, 1, gg.rgba(0, 0, 255, 128))
	C.native_draw_rounded_rect_srgb(2, 3, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
	assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
	assert C.vox_test_end_filtered_shape(target) == 1
	// The opaque foreground covers the shadow even at its lower right.
	p := (8 * 16 + 7) * 4
	assert pixels[p..p + 4] == [u8(255), 0, 0, 255]
	// Chromium over white, at the center and along three edges.
	for sample in [[9, 9, 128], [7, 10, 142], [10, 11, 171], [9, 4, 247]] {
		i := (sample[1] * 16 + sample[0]) * 4
		assert math.abs(int(pixels[i]) - sample[2]) <= 1, 'red=${pixels[i]}'
		assert pixels[i] == pixels[i + 1]
		assert pixels[i + 2] == 255 && pixels[i + 3] == 255
	}
}

fn test_chromium_blur_softens_the_merged_shadow_and_foreground() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4, init: 255}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_spatial_css_filter_layer(16, 16)
	C.native_add_css_filter_operation(0, 2, 0, 0, gg.Color{})
	C.native_add_css_filter_operation(1, 4, 3, 1, gg.rgba(0, 0, 255, 128))
	C.native_draw_rounded_rect_srgb(2, 3, 6, 6, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
	assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
	assert C.vox_test_end_filtered_shape(target) == 1
	// Chromium drop-shadow(4px 3px 1px rgba(0,0,255,.5)) blur(2px) over white.
	for sample in [[7, 8, 200, 109, 164], [9, 9, 178, 155, 232], [10, 11, 202, 199, 253],
		[2, 3, 255, 164, 164], [0, 0, 255, 249, 249]] {
		p := (sample[1] * 16 + sample[0]) * 4
		for c in 0 .. 3 {
			assert math.abs(int(pixels[p + c]) - sample[c + 2]) <= 1, 'channel=${c} actual=${pixels[p + c]}'
		}
		assert pixels[p + 3] == 255
	}
}

fn test_chromium_sharp_shadow_respects_filter_order_and_fractional_offsets() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	for opacity_first in [false, true] {
		mut pixels := []u8{len: 16 * 16 * 4, init: 255}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_css_filter_layer(16, 16)
		// Native operations wrap their input, in reverse CSS order.
		if !opacity_first {
			C.native_add_css_filter_operation(2, .5, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
		}
		C.native_add_css_filter_operation(1, 4.5, -3.25, 0, gg.rgba(39, 54, 120, 168))
		if opacity_first {
			C.native_add_css_filter_operation(2, .5, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
		}
		C.native_draw_rounded_rect_srgb(2, 5, 8, 8, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(35, 91, 240, 255), 1, 0, 1)
		assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
		assert C.vox_test_end_filtered_shape(target) == 1
		// Chromium puts the shadow at (6,1). Only opacity applied to
		// the source lets that shadow show through the foreground.
		assert pixels[(1 * 16 + 5) * 4] == 255
		assert pixels[(0 * 16 + 6) * 4] == 255
		assert math.abs(int(pixels[(1 * 16 + 6) * 4]) - 184) <= 1
		overlap := (5 * 16 + 6) * 4
		expected := if opacity_first { [110, 141, 226] } else { [145, 173, 247] }
		for c in 0 .. 3 {
			assert math.abs(int(pixels[overlap + c]) - expected[c]) <= 1
		}
	}
}

fn test_chromium_second_shadow_includes_the_first_shadow_in_its_mask() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	mut pixels := []u8{len: 16 * 16 * 4, init: 255}
	target := C.vox_test_begin_filtered_shape(pixels.data)
	assert target != unsafe { nil }
	C.native_begin_css_filter_layer(16, 16)
	// The blue copy goes to the right. Green copies of both go below.
	C.native_add_css_filter_operation(1, 0, 5, 0, gg.rgba(0, 255, 0, 255))
	C.native_add_css_filter_operation(1, 5, 0, 0, gg.rgba(0, 0, 255, 255))
	C.native_draw_rounded_rect_srgb(1, 1, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
	assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
	assert C.vox_test_end_filtered_shape(target) == 1
	for sample in [[1, 1, 255, 0, 0], [6, 1, 0, 0, 255], [1, 6, 0, 255, 0],
		[6, 6, 0, 255, 0], [5, 6, 255, 255, 255]] {
		p := (sample[1] * 16 + sample[0]) * 4
		for c in 0 .. 3 {
			assert pixels[p + c] == sample[c + 2]
		}
	}
}

fn test_chromium_blur_before_between_and_after_two_shadows() {
	env := filtered_shape_test_scale()
	defer { env.restore() }
	for blur in 0 .. 3 {
		mut pixels := []u8{len: 16 * 16 * 4, init: 255}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_spatial_css_filter_layer(16, 16)
		// With separated copies, all three orders have the same coverage
		// at their centers. The bottom right copy needs both shadows.
		for i in 0 .. 3 {
			if i == blur {
				C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
			} else if i < 1 || (i == 1 && blur == 0) {
				C.native_add_css_filter_operation(1, 0, 7, 0, gg.rgba(0, 255, 0, 255))
			} else {
				C.native_add_css_filter_operation(1, 7, 0, 0, gg.rgba(0, 0, 255, 255))
			}
		}
		C.native_draw_rounded_rect_srgb(2, 2, 3, 3, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
		assert C.native_try_end_chromium_blur(0, 0, 0, 0, 0, 0) == 1
		assert C.vox_test_end_filtered_shape(target) == 1
		for sample in [[3, 3, 0], [10, 3, 2], [3, 10, 1], [10, 10, 1]] {
			p := (sample[1] * 16 + sample[0]) * 4
			for c in 0 .. 3 {
				expected := if c == sample[2] { 255 } else { 56 }
				assert math.abs(int(pixels[p + c]) - expected) <= 1, 'blur=${blur} channel=${c} value=${pixels[p + c]}'
			}
		}
	}
}
