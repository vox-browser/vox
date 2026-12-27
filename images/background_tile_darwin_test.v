// vtest build: macos
module main

fn background_test_rgba() []u8 {
	mut rgba := []u8{}
	for _ in 0 .. 8 {
		rgba << [u8(255), 0, 0, 255].repeat(2)
		rgba << [u8(0), 0, 255, 0].repeat(2)
		rgba << [u8(0), 255, 0, 255].repeat(4)
	}
	return rgba
}

fn test_fractional_png_background_preserves_premultiplied_color_and_crop() {
	bytes := $embed_file('@VMODROOT/Tests/Browser/Brave/resources/avatar-clip-color.png').to_bytes()
	rgba := background_test_rgba()
	// The first pixel samples x=1.125 on the four-column upload. Its
	// neighbors are opaque red and transparent blue, with 3/8 red coverage.
	crop := [f64(.5), .5, 7, 7]!
	tile := sampled_png_background_pixels(bytes, rgba, 8, 8, crop, 2, 2, [4, 4]!, true) or { panic('crop') }
	assert tile.len == 16
	for i in [0, 8] {
		assert tile[i] in [u8(95), 96] && tile[i + 3] == tile[i]
		assert tile[i + 1] == 0 && tile[i + 2] == 0
		assert tile[i + 4..i + 8] == [u8(0), 255, 0, 255]
	}
	assert sampled_png_background_pixels(bytes, rgba, 8, 8, [f64(0), 2, 7, 7]!, 2, 2, [4, 4]!, true) == none
	assert sampled_png_background_pixels(bytes, rgba, 8, 8, crop, 7, 7, [8, 8]!, true) == none
	assert sampled_png_background_pixels(bytes[..32], rgba, 8, 8, crop, 2, 2, [4, 4]!, true) == none
	assert sampled_png_background_pixels(bytes, rgba[..255], 8, 8, crop, 2, 2, [4, 4]!, true) == none
}

fn test_background_png_first_decode_is_stable_across_crops_and_new_levels() {
	mut history := PngBackgroundHistory{}
	small, medium := [10, 10]!, [19, 19]!
	large, full := [37, 37]!, [73, 73]!
	assert history.select_decode(1, medium, medium) == medium
	assert history.select_decode(1, small, small) == medium
	assert history.select_decode(1, medium, full) == medium
	assert history.select_decode(1, large, large) == full
	assert history.select_decode(1, small, small) == medium
	assert history.select_decode(2, small, small) == small
	assert history.select_decode(2, large, large) == large
	assert history.select_decode(2, medium, medium) == large
	for i in 3 .. 36 {
		assert history.select_decode(u64(i), small, full) == full
	}
	assert history.select_decode(1, small, small) == small
}

fn test_png_background_upload_history_obeys_resource_and_compositor_scope() {
	mut app := BrowserApp{}
	previous := png_decode_scope.scope
	defer { set_chromium_image_decode_scope(previous) }
	set_chromium_image_decode_scope(0)
	first := app.png_background_resource('badge.png', 'original')
	assert first == app.png_background_resource('badge.png', 'original')
	assert first != app.png_background_resource('other.png', 'original')
	assert first != app.png_background_resource('badge.png', 'updated')
	set_chromium_image_decode_scope(1)
	assert first != app.png_background_resource('badge.png', 'original')
	set_chromium_image_decode_scope(0)
	app.navigation_generation++
	assert first != app.png_background_resource('badge.png', 'original')
}

fn test_unclamped_fractional_png_background_samples_the_expanded_image() {
	bytes := $embed_file('@VMODROOT/Tests/Browser/Brave/resources/avatar-clip-color.png').to_bytes()
	rgba := background_test_rgba()
	// Three pixels span 3.5 decoded texels. The outer red pixel retains
	// two thirds coverage, with no blue bleeding in from transparent texels.
	tile := sampled_png_background_pixels(bytes, rgba, 8, 8, [f64(.5), .5, 7, 7]!,
		3, 3, [4, 4]!, false) or { panic('filtered crop') }
	assert tile.len == 36
	for i in [0, 12, 24] {
		assert tile[i] in [u8(169), 170, 171] && tile[i + 3] == tile[i]
		assert tile[i + 1] == 0 && tile[i + 2] == 0
		assert tile[i + 5] in [u8(127), 128] && tile[i + 7] == tile[i + 5]
		assert tile[i + 8..i + 12] == [u8(0), 255, 0, 255]
	}
}
