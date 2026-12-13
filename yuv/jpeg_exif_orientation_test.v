module yuv

fn test_jpeg_exif_orientation_reads_all_values_and_skips_other_app1_segments() {
	mut bytes := [u8(255), 216, 255, 225, 0, 5, 88, 77, 80,
		255, 225, 0, 34, 69, 120, 105, 102, 0, 0, 73, 73, 42, 0, 8, 0, 0, 0,
		1, 0, 18, 1, 3, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 255, 218]
	for orientation in 1 .. 9 {
		bytes[37] = u8(orientation)
		assert jpeg_exif_orientation(bytes)? == orientation
		assert jpeg_plane_orientation_supported(bytes) == (orientation == 1)
	}
	bytes[37] = 9
	assert jpeg_exif_orientation(bytes) == none
	bytes[37] = 1
	bytes[31] = 4 // Orientation must be one SHORT, not LONG.
	assert jpeg_exif_orientation(bytes) == none
}
