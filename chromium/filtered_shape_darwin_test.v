// vtest build: macos
module main

import gg
import os
import painting

#include "@VMODROOT/chromium/filtered_shape_test.h"

fn C.vox_test_begin_filtered_shape(pixels &u8) voidptr
fn C.vox_test_end_filtered_shape(target voidptr) i32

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
	previous_delay := os.getenv_opt('LADYBIRD_SCREENSHOT_DELAY_SECONDS')
	previous_scale := os.getenv_opt('LADYBIRD_SCREENSHOT_SCALE')
	os.setenv('LADYBIRD_SCREENSHOT_DELAY_SECONDS', '0', true)
	os.setenv('LADYBIRD_SCREENSHOT_SCALE', '1', true)
	defer {
		if value := previous_delay {
			os.setenv('LADYBIRD_SCREENSHOT_DELAY_SECONDS', value, true)
		} else {
			os.unsetenv('LADYBIRD_SCREENSHOT_DELAY_SECONDS')
		}
		if value := previous_scale {
			os.setenv('LADYBIRD_SCREENSHOT_SCALE', value, true)
		} else {
			os.unsetenv('LADYBIRD_SCREENSHOT_SCALE')
		}
	}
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
