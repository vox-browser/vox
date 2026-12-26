// vtest build: macos
module ggshape

import crypto.sha256

fn test_adjacent_svg_paths_share_samples_until_the_resolve() {
	// Two triangles form one square; resolving each triangle separately leaves
	// a seam along their shared diagonal. Independent pre-migration Graphite
	// oracle: 59b9b9a5d65da5d69b196474afc5eb48c9e71e21f3fddfc04b986aa9d2a47c54.
	mut segments := [][]f32{}
	for points in [[[f32(2.5), 2.5], [f32(20.5), 2.5], [f32(2.5), 20.5]],
		[[f32(20.5), 2.5], [f32(20.5), 20.5], [f32(2.5), 20.5]]] {
		mut data := []f32{}
		for i, point in points {
			data << if i == 0 { f32(0) } else { f32(1) }
			data << point
			data << []f32{len: 9}
		}
		data << f32(5)
		data << []f32{len: 11}
		segments << data
	}
	mut paths := []C.VoxGraphitePath{}
	for data in segments {
		paths << C.VoxGraphitePath{
			matrix:        [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
			segments:      data.data
			segment_count: 4
			red:           13
			green:         13
			blue:          13
			alpha:         255
			opacity:       1
		}
	}
	parent := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	viewport := [f32(0), 0, 24, 24]!
	for flags in [i32(0), 1, 2, 3, 6, 7] {
		mut pixels := []u8{len: 24 * 24 * 4, init: u8(252)}
		for i in 0 .. 24 * 24 { pixels[i * 4 + 3] = 255 }
		assert draw_svg_image(pixels.data, 24, 24, 24 * 4, flags, paths.data, 2, &parent[0], &viewport[0], [][12]f32{}) == 1
		expected := if flags & 1 != 0 {
			'bbd1707a4c42381ef8a5d2b58ac4b983edf7b5da19038031c1d61d61c588d9d4'
		} else {
			'466e6260a5ee6d23bcdc1b266e73d04731705272383653e87157d266127d2d41'
		}
		assert sha256.sum(pixels).hex() == expected, 'flags=${flags}'
	}
}

fn test_svg_batch_cache_tracks_dash_intervals_and_phase_by_value() {
	data := [f32(0), 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 24, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	mut intervals := [4.0, 4.0]
	matrix := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	viewport := [f32(0), 0, 24, 8]!
	mut path := C.VoxGraphitePath{
		matrix:         matrix
		segments:       data.data
		segment_count:  2
		stroke:         1
		stroke_width:   2
		alpha:          255
		dash_count:     2
		dash_intervals: intervals.data
	}
	for step in 0 .. 4 {
		// Reuse the same interval storage, then change only the phase.
		intervals[0] = if step in [1, 2] { 2.0 } else { 4.0 }
		path.dash_offset = if step == 2 { 2.0 } else { 0.0 }
		mut pixels := []u8{len: 24 * 8 * 4}
		assert draw_svg_image(pixels.data, 24, 8, 24 * 4, 6, &path, 1, &matrix[0],
			&viewport[0], [][12]f32{}) == 1
		for x in 0 .. 24 {
			phase := (x + int(path.dash_offset)) % int(intervals[0] + intervals[1])
			expected := if phase < int(intervals[0]) { u8(255) } else { u8(0) }
			assert pixels[(4 * 24 + x) * 4 + 3] == expected
		}
	}
	path.dash_count = 1
	assert !path_supported(&path)
	path.dash_count = 2
	path.dash_intervals = unsafe { nil }
	assert !path_supported(&path)
}

fn svg_batch_square_segments() []f32 {
	return [f32(0), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 24, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0,
		5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
}

fn test_svg_batch_intersects_and_caches_each_rounded_clip() {
	data := svg_batch_square_segments()
	matrix := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	path := C.VoxGraphitePath{matrix: matrix, segments: data.data, segment_count: 5, alpha: 255}
	viewport := [f32(0), 0, 24, 24]!
	region := SurfaceRegion{surface_width: 24, surface_height: 24, width: 24, height: 24}
	outer := [f32(0), 0, 24, 24, 12, 12, 0, 0, 0, 0, 0, 0]!
	flags := i32(svg_force_msaa | svg_hard_viewport | svg_direct_clip)
	for radius in [f32(12), 1, 12] {
		// Change only the second clip's top-right corner between draws.
		inner := [f32(0), 0, 24, 24, 0, 0, radius, radius, 0, 0, 0, 0]!
		mut full := []u8{len: 24 * 24 * 4}
		mut tile := []u8{len: full.len}
		assert draw_svg_image(full.data, 24, 24, 96, flags, &path, 1, &matrix[0],
			&viewport[0], [outer, inner]) == 1
		assert draw_svg_image_region(tile.data, 96, region, flags, &path, 1, &matrix[0],
			&viewport[0], [outer, inner]) == 1
		assert full == tile
		assert full[(24 + 1) * 4 + 3] == 0
		assert full[(24 + 22) * 4 + 3] == if radius == 12 { u8(0) } else { u8(255) }
		assert full[(12 * 24 + 12) * 4 + 3] == 255
	}
}

fn test_svg_child_opacity_resolves_before_shared_rounded_clip() {
	data := svg_batch_square_segments()
	matrix := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	base := C.VoxGraphitePath{matrix: matrix, segments: data.data, segment_count: 5, alpha: 255}
	viewport := [f32(0), 0, 24, 24]!
	clip := [f32(0), 0, 24, 24, 12, 12, 12, 12, 12, 12, 12, 12]!
	flags := i32(svg_isolated | svg_hard_viewport)
	region := SurfaceRegion{surface_width: 24, surface_height: 24, width: 24, height: 24}
	mut reference := []u8{len: 24 * 24 * 4}
	assert draw_svg_image(reference.data, 24, 24, 96, flags, &base, 1, &matrix[0],
		&viewport[0], [clip]) == 1
	mut paths := [base, C.VoxGraphitePath{ ...base, red: 255, layer_count: 2 },
		C.VoxGraphitePath{ ...base, blue: 255 }]
	for alpha in [f32(0.5), 0.25, 0.5] {
		paths[1].layer_opacity = alpha
		mut full := []u8{len: reference.len}
		mut tile := []u8{len: reference.len}
		assert draw_svg_image(full.data, 24, 24, 96, flags, paths.data, 3, &matrix[0],
			&viewport[0], [clip]) == 1
		assert draw_svg_image_region(tile.data, 96, region, flags, paths.data, 3, &matrix[0],
			&viewport[0], [clip]) == 1
		assert full == tile
		// The opaque blue paint occludes all red before the child fades.
		center := (12 * 24 + 12) * 4
		assert full[center..center + 4] == [u8(alpha * 256), 0, 0, 255]
		for i in 0 .. 24 * 24 {
			assert full[i * 4 + 3] == reference[i * 4 + 3]
		}
	}
	paths[1].layer_count = 3
	mut unchanged := reference.clone()
	assert draw_svg_image(unchanged.data, 24, 24, 96, flags, paths.data, 3, &matrix[0],
		&viewport[0], [clip]) == 0
	assert unchanged == reference
}

fn test_svg_nested_layers_restore_inside_out_on_shared_boundaries() {
	data := svg_batch_square_segments()
	matrix := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	base := C.VoxGraphitePath{matrix: matrix, segments: data.data, segment_count: 5, alpha: 255}
	viewport := [f32(0), 0, 24, 24]!
	flags := i32(svg_isolated | svg_hard_viewport)
	region := SurfaceRegion{surface_width: 24, surface_height: 24, width: 24, height: 24}
	red := C.VoxGraphitePath{ ...base, red: 255, layer_count: 2, layer_opacity: 0.5 }
	blue := C.VoxGraphitePath{ ...base, blue: 255, layer_count: 1, layer_opacity: 0.5 }
	opener := C.VoxGraphitePath{layer_count: 2, layer_opacity: 0.5}
	center := (12 * 24 + 12) * 4
	for i, paths in [[base, red, blue], [base, opener, blue],
		[base, C.VoxGraphitePath{ ...opener, layer_opacity: 0.25 }, blue]] {
		mut full := []u8{len: 24 * 96}
		mut tile := []u8{len: full.len}
		assert draw_svg_image(full.data, 24, 24, 96, flags, paths.data, 3, &matrix[0],
			&viewport[0], []) == 1
		assert draw_svg_image_region(tile.data, 96, region, flags, paths.data, 3, &matrix[0],
			&viewport[0], []) == 1
		assert full == tile
		assert full[center..center + 4] == [[u8(64), 0, 64, 255], [u8(64), 0, 0, 255],
			[u8(32), 0, 0, 255]][i]
	}
	for paths in [
		[red, red, base],
		[opener, C.VoxGraphitePath{ ...blue, layer_opacity: 0 }],
		[base, C.VoxGraphitePath{ ...opener, layer_count: 1 }],
	] {
		mut full := []u8{len: 24 * 96, init: 99}
		assert draw_svg_image(full.data, 24, 24, 96, flags, paths.data, i32(paths.len),
			&matrix[0], &viewport[0], []) == 0
		assert full.all(it == 99)
	}
}

fn test_svg_isolated_gradient_dither_uses_fill_bounds_inside_padded_viewport() {
	data := svg_batch_square_segments()
	identity := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	stops := [f32(0.89), 0.72, 0.1, 1, 0, 0.82, 0.53, 0, 1, 1]
	fill := C.VoxGraphitePath{
		matrix:          [f32(0.875), 0, 1, 0, 0.875, 2, 0, 0, 1]!
		segments:        data.data
		segment_count:   5
		gradient:        1
		gradient_points: [f32(0), 0, 0, 24, 0, 0]!
		gradient_matrix: identity
		stops:           stops.data
		stop_count:      2
		opacity:         1
	}
	flags := i32(svg_isolated | svg_hard_viewport)
	padded := [f32(0), 0, 24, 24]!
	tight := [f32(1), 2, 21, 21]!
	mut actual := []u8{len: 24 * 96}
	mut expected := []u8{len: actual.len}
	assert draw_svg_image(expected.data, 24, 24, 96, flags, &fill, 1, &identity[0],
		&tight[0], []) == 1
	assert draw_svg_image(actual.data, 24, 24, 96, flags, &fill, 1, &identity[0],
		&padded[0], []) == 1
	assert actual[(12 * 24 + 12) * 4 + 3] == 255
	assert sha256.sum(actual) == sha256.sum(expected)
}

fn test_svg_gradient_layer_bounds_include_siblings_and_defer_strokes() {
	data := svg_batch_square_segments()
	fill := C.VoxGraphitePath{
		matrix:        [f32(1), 0, 10, 0, 1, 4, 0, 0, 1]!
		segments:      data.data
		segment_count: 5
		gradient:      1
	}
	mut batch := [C.VoxGraphitePath{layer_count: 2, layer_opacity: 0.5}, fill,
		C.VoxGraphitePath{ ...fill, gradient: 0, matrix: [f32(1), 0, 22, 0, 1, 2, 0, 0, 1]! }]
	bounds := svg_gradient_layer_bounds(batch.data, 3) or { panic('missing bounds') }
	assert bounds.left() == 10 && bounds.right() == 46
	assert bounds.top() == 2 && bounds.bottom() == 28
	batch[2].stroke = 1
	assert svg_gradient_layer_bounds(batch.data, 3) == none
}
