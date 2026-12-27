module ggshape

import crypto.sha256
import platform

#include "@DIR/rounded_image_clip_test.h"

fn C.vox_test_rounded_image_clip(pixels &u8, size int, scale int) int

fn test_rounded_image_clip_matches_brave_coverage() {
	mask := rounded_image_clip_mask(16, 16, 8) or { panic('clip mask failed') }
	// Alpha coverage recovered from the immutable black-image Brave fixture.
	assert sha256.hexhash(mask.bytestr()) == '7c7050965ded24b8529d90434c1262be465ebc48424cebbf082c5b1cbca3ea11'
	mut pixels := []u8{len: 16 * 16 * 4}
	assert C.vox_test_rounded_image_clip(pixels.data, 16, 1) == 1
	assert sha256.hexhash(pixels.bytestr()) == '8eb655522e3232c5423a82da8b59f4a95d65c283b54060f84514765fb2b28320'
}

fn test_rounded_image_clip_rejects_unbounded_allocations() {
	assert rounded_image_clip_mask(0, 16, 8) == none
	assert rounded_image_clip_mask(16, 0, 8) == none
	assert rounded_image_clip_mask(1024 * 1024 + 1, 2, 8) == none
	assert rounded_image_clip_mask(16, 16, 0) == none
}

fn test_retina_rounded_image_clip_cache_survives_frame_scratch() {
	mut first := []u8{len: 32 * 32 * 4}
	mut second := first.clone()
	mut scratch := platform.begin_thread_scratch('rounded clip construction')
	assert C.vox_test_rounded_image_clip(first.data, 32, 2) == 1
	scratch.finish()
	assert C.vox_test_rounded_image_clip(second.data, 32, 2) == 1
	assert first == second
	// Same black-image Brave fixture, captured at native scale 2.
	assert sha256.hexhash(second.bytestr()) == '81e1d706c3356e5027c40168449bf1f7a2e8d6a9cdc2b10b11896dcbd0d4d07f'
}

fn C.vox_test_overflow_clip(pixels &u8, x f32, width f32, scale_y f32) int

fn test_rounded_overflow_uses_chromium_inner_corner_coverage() {
	// A 16px box with a 1px transparent border and a 2px outer radius.
	// Chromium leaves 37 levels of white at each inner corner.
	mut pixels := []u8{len: 16 * 16 * 4}
	assert C.vox_test_overflow_clip(pixels.data, 1, 14, 1) == 1
	for y in 0 .. 16 {
		for x in 0 .. 16 {
			expected := if x in [0, 15] || y in [0, 15] {
				255
			} else if x in [1, 14] && y in [1, 14] {
				37
			} else {
				0
			}
			i := (16 * y + x) * 4
			assert pixels[i] == expected, 'pixel at ${x},${y} was ${pixels[i]}'
			assert pixels[i + 3] == 255
		}
	}
}

fn test_rounded_overflow_keeps_fractional_scaled_and_large_clips_on_the_path() {
	mut pixels := []u8{len: 16 * 16 * 4}
	assert C.vox_test_overflow_clip(pixels.data, 1.25, 14, 1) == 0
	assert C.vox_test_overflow_clip(pixels.data, 1, 13.5, 1) == 0
	assert C.vox_test_overflow_clip(pixels.data, 1, 14, 2) == 0
	assert C.vox_test_overflow_clip(pixels.data, 1, 300, 1) == 0
}

fn test_rounded_clip_cache_reuses_slots_after_many_distinct_sizes() {
	mut pixels := []u8{len: 4096}
	small := [8]f32{init: 3}
	large := [8]f32{init: 10}
	for size in 32 .. 49 {
		assert document_rounded_image_clip_mask(pixels.data, i32(size), 16, &small[0]) == 1
	}
	assert document_rounded_image_clip_mask(pixels.data, 64, 64, &large[0]) == 1
	first := pixels.clone()
	next := rounded_image_clip_cache.next
	pixels = []u8{len: 4096}
	assert document_rounded_image_clip_mask(pixels.data, 64, 64, &large[0]) == 1
	assert rounded_image_clip_cache.next == next
	assert pixels == first
	assert pixels[0] == 0 && pixels[32 * 64 + 32] == 255
	assert document_rounded_image_clip_mask(pixels.data, 0, 16, &small[0]) == 0
}

fn C.vox_test_corner_clip(pixels &u8, size int, scale int, radii &f32, image int) int

fn test_elliptical_clip_matches_chromium_and_keys_both_axes() {
	mut pixels := []u8{len: 16 * 16 * 4}
	mut radii := [f32(7), 3, 7, 3, 7, 3, 7, 3]!
	assert C.vox_test_corner_clip(pixels.data, 16, 1, &radii[0], 0) == 1
	// Chromium, black child on white with border-radius 7px / 3px.
	assert pixels[2 * 4] == 176
	assert pixels[32 * 4] == 30
	first := pixels.clone()
	radii[7] = 7
	assert C.vox_test_corner_clip(pixels.data, 16, 1, &radii[0], 0) == 1
	assert first[13 * 16 * 4] != pixels[13 * 16 * 4]
	assert first[..8 * 16 * 4] == pixels[..8 * 16 * 4]
}

fn test_asymmetric_image_and_overflow_clip_keep_css_corner_order() {
	radii := [f32(10), 4, 2, 9, 0, 0, 5, 8]!
	for scale in [1, 2] {
		size := 16 * scale
		for image in [0, 1] {
			mut pixels := []u8{len: size * size * 4}
			assert C.vox_test_corner_clip(pixels.data, size, scale, &radii[0], image) == 1
			assert pixels[(size * size - 1) * 4] == 0
			assert pixels[(size - 1) * size * 4] == 255
			if scale == 1 {
				assert pixels[14 * 4] == 92
				assert pixels[32 * 4] == 169
			}
		}
	}
}

fn test_corner_clip_rejects_invalid_radii_and_square_corners() {
	mut pixels := []u8{len: 16 * 16 * 4}
	mut radii := [8]f32{}
	assert C.vox_test_corner_clip(pixels.data, 16, 1, &radii[0], 0) == 0
	radii[0] = 5
	radii[1] = 3
	radii[7] = -1
	assert C.vox_test_corner_clip(pixels.data, 16, 1, &radii[0], 1) == 0
	assert document_rounded_image_clip_mask(pixels.data, 16, 16, unsafe { nil }) == 0
}
