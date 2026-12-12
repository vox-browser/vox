module main

// A cached shape result is reused only for identical inputs: the shape,
// the rectangles its clip-out pointer names, its placement, the raster grid
// and the backdrop pixels.
fn test_shape_result_keys_cover_every_input_and_round_trip_pixels() {
	mut pixels := []u8{len: 8 * 4 * 4, init: 7}
	mut shape := C.VoxGraphiteShape{}
	shape.fill = 1
	shape.red = 200
	clips := [f32(0), 0, 2, 2]
	shape.clip_outs = unsafe { &f32(clips.data) }
	shape.clip_out_count = 1
	base := shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape) or { panic('no key') }
	same := shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape) or { panic('no key') }
	assert base == same
	// A different copy of the same clip rectangles is the same input.
	mut other_clips := clips.clone()
	shape.clip_outs = unsafe { &f32(other_clips.data) }
	assert shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape)? == base
	other_clips[2] = 3
	assert shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape)? != base
	other_clips[2] = 2
	pixels[17] = 9
	assert shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape)? != base
	pixels[17] = 7
	assert shape_result_key(pixels.data, 8, 4, 32, 1, 4, 5, &shape)? != base
	shape.red = 201
	assert shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape)? != base
	shape.red = 200
	previous := document_geometry_grid
	document_geometry_grid = DocumentGeometryGrid{width: 64, height: 64, columns: 2, rows: 2}
	assert shape_result_key(pixels.data, 8, 4, 32, 1, 3, 5, &shape)? != base
	document_geometry_grid = previous

	mut drawn := []u8{len: pixels.len, init: u8(index)}
	shape_result_cache_store(base, drawn.data, drawn.len, 1)
	mut target := []u8{len: pixels.len}
	assert shape_result_cache_lookup(base, target.data, target.len)? == 1
	assert target == drawn
	assert shape_result_cache_lookup(ShapeResultKey{base.first, base.second + 1}, target.data,
		target.len) == none
}
