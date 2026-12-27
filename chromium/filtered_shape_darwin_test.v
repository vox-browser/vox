// vtest build: macos
module main

import gg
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
	for combined in [false, true] {
		mut pixels := []u8{len: 16 * 16 * 4, init: 255}
		target := C.vox_test_begin_filtered_shape(pixels.data)
		assert target != unsafe { nil }
		C.native_begin_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(2, .5, f32(int(painting.ColorFilterType.opacity)), 0, gg.Color{})
		C.native_begin_spatial_css_filter_layer(16, 16)
		C.native_add_css_filter_operation(0, 1, 0, 0, gg.Color{})
		if combined {
			C.native_add_css_filter_operation(2, 1, f32(int(painting.ColorFilterType.brightness)), 0, gg.Color{})
		}
		C.native_draw_rounded_rect_srgb(4, 2, 6, 8, 0, 0, 0, 0, 0, 0, 0, 0,
			1, 0, 0, 1, 0, 0, 0, 0, 0, 16, 16, gg.rgba(255, 0, 0, 255), 1, 0, 1)
		if combined {
			assert C.native_try_end_chromium_blur(0, 0, 0) == 0
			C.native_end_css_filter_layer()
		} else {
			assert C.native_try_end_chromium_blur(0, 0, 0) == 1
		}
		assert C.native_try_end_chromium_blur(0, 0, 0) == 0
		C.native_end_css_filter_layer()
		assert C.vox_test_end_filtered_shape(target) == 1
		center := (5 * 16 + 6) * 4
		assert pixels[center] == 255
		assert pixels[center + 1] >= 126 && pixels[center + 1] <= 131
		assert pixels[(15 * 16 + 6) * 4 + 1] == 255
		if !combined {
			// The cropped image retains its original offset. The outer layer
			// halves the blurred edge's 179/255 coverage exactly once.
			edge := (5 * 16 + 4) * 4
			assert pixels[edge + 1] in [u8(165), 166, 167]
			assert pixels[edge + 1] == pixels[edge + 2]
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
	assert C.native_try_end_chromium_blur(0, 0, 0) == 1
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
