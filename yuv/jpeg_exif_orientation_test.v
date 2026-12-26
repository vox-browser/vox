module yuv

fn test_jpeg_exif_orientation_reads_all_values_and_skips_other_app1_segments() {
	mut bytes := [u8(255), 216, 255, 225, 0, 5, 88, 77, 80,
		255, 225, 0, 34, 69, 120, 105, 102, 0, 0, 73, 73, 42, 0, 8, 0, 0, 0,
		1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 255, 218]
	for orientation in 1 .. 9 {
		bytes[37] = u8(orientation)
		assert jpeg_exif_orientation(bytes)? == orientation
		assert jpeg_plane_orientation_supported(bytes) == (orientation == 1)
		assert jpeg_scaled_paint_supported(bytes) == (orientation == 1)
	}
	bytes[37] = 9
	assert jpeg_exif_orientation(bytes) == none
	bytes[37] = 1
	bytes[31] = 4 // Orientation must be one SHORT, not LONG.
	assert jpeg_exif_orientation(bytes) == none
}

fn test_scaled_jpeg_paint_accepts_only_one_complete_srgb_profile() {
	profile := $embed_file('@VMODROOT/Tests/Browser/Brave/input/decode-alpha-tagged.webp').to_bytes()[38..626]
	size := profile.len + 16
	mut jpeg := [u8(0xff), 0xd8, 0xff, 0xe2, u8(size >> 8), u8(size)]
	jpeg << 'ICC_PROFILE\x00'.bytes()
	jpeg << [u8(1), 1]
	profile_start := jpeg.len
	jpeg << profile
	jpeg << [u8(0xff), 0xda]
	assert jpeg_scaled_paint_supported(jpeg)
	// A second D50 adaptation of sRGB has a slightly different blue Z.
	blue_z := profile_start + 480 + 16
	jpeg[blue_z + 3] = 0xbe // 46782 in 16.16 fixed point
	assert jpeg_scaled_paint_supported(jpeg)
	for n in 0 .. jpeg.len {
		assert !jpeg_scaled_paint_supported(jpeg[..n])
	}
	// Corrupt the segment length, terminator, sequence, count, primary or curve.
	for at in [4, 17, 18, 19, blue_z + 2, profile_start + 520 + 12] {
		mut invalid := jpeg.clone()
		invalid[at] ^= 2
		assert !jpeg_scaled_paint_supported(invalid)
		if at != 4 {
			assert jpeg_plane_orientation_supported(invalid)
		}
	}
	mut duplicate := jpeg[..jpeg.len - 2].clone()
	duplicate << jpeg[2..]
	assert !jpeg_scaled_paint_supported(duplicate)
}
