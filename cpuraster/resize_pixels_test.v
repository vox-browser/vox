module cpuraster

fn test_premultiplied_upload_resize_keeps_alpha_and_source_storage() {
	source := [u8(0), 0, 0, 0, 0, 0, 128, 128]
	copy := source.clone()
	output := resize_premultiplied_rgba(source, 2, 1, 1, 1) or { panic('resize') }
	assert output == [u8(0), 0, 64, 64]
	assert source == copy
	assert resize_premultiplied_rgba(source[..4], 2, 1, 1, 1) == none
	assert resize_premultiplied_rgba(source, 2, 1, 0, 1) == none
}

fn test_minified_rgba_subset_preserves_fractional_texel_centers() {
	// Centers at 1.25 and 3.25 mix adjoining columns with 3/4 right coverage.
	row := [u8(0), 0, 0, 0, 80, 0, 0, 80, 0, 40, 0, 40, 0, 0, 200, 200, 0, 0, 0, 255]
	pixels := row.repeat(2)
	crop := [f64(.25), 0, 4, 2]!
	output := downsample_rgba_subset(pixels, 5, 2, crop, 2, 1) or { panic('subset') }
	assert output == [u8(60), 0, 0, 60, 0, 10, 150, 160]
	assert downsample_rgba_subset(pixels, 5, 2, crop, 5, 1) == none
	assert downsample_rgba_subset(pixels, 5, 2, [f64(1.25), 0, 4, 2]!, 2, 1) == none
	assert downsample_rgba_subset(pixels[..39], 5, 2, crop, 2, 1) == none
}
