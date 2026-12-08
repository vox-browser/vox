module imageraster

fn test_all_exif_orientations_preserve_rgba_and_non_square_dimensions() {
	mut source := []u8{}
	for value in 1 .. 7 { source << [u8(value), u8(value + 10), u8(value + 20), u8(value + 30)] }
	expected := [[1, 2, 3, 4, 5, 6], [3, 2, 1, 6, 5, 4], [6, 5, 4, 3, 2, 1],
		[4, 5, 6, 1, 2, 3], [1, 4, 2, 5, 3, 6], [4, 1, 5, 2, 6, 3],
		[6, 3, 5, 2, 4, 1], [3, 6, 2, 5, 1, 4]]
	for orientation in 1 .. 9 {
		image := orient_rgba(source, 3, 2, 12, orientation) or { panic('orientation') }
		assert image.width == if orientation >= 5 { 2 } else { 3 }
		assert image.height == if orientation >= 5 { 3 } else { 2 }
		for i, value in expected[orientation - 1] {
			assert image.pixels[i * 4 .. i * 4 + 4] == [u8(value), u8(value + 10), u8(value + 20), u8(value + 30)]
		}
	}
	assert source[0] == 1 && source[20] == 6
}

fn test_orient_rgba_checks_strides_and_compacts_padded_rows() {
	input := [u8(1), 2, 3, 4, 99, 99, 99, 99, 5, 6, 7, 8, 99, 99, 99, 99]
	assert orient_rgba(input, 1, 2, 8, 1)?.pixels == [u8(1), 2, 3, 4, 5, 6, 7, 8]
	assert orient_rgba(input, 1, 2, 8, 4)?.pixels == [u8(5), 6, 7, 8, 1, 2, 3, 4]
	assert orient_rgba(input, 2, 2, 4, 1) == none
	assert orient_rgba(input, 1, 3, 8, 1) == none
	assert orient_rgba(input, 1, 2, 8, 0) == none
	assert orient_rgba(input, 1, 2, 8, 9) == none
}
