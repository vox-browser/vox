// vtest build: macos
module ggshape

import platform

$if !macos {
	$compile_error('The gg.canvas browser adapters currently require macOS')
}

// A compositor tile much larger than the leaf drawn inside it.
const tile_width = 96

const tile_height = 56

const leaf = SurfaceRegion{
	surface_width:  tile_width
	surface_height: tile_height
	x:              11
	y:              7
	width:          45
	height:         33
}

// Row padding that a transfer must neither read as pixels nor overwrite.
const leaf_pitch = leaf.width * 4 + 12

fn tile_backdrop() []u8 {
	mut pixels := []u8{len: tile_width * tile_height * 4}
	for y in 0 .. tile_height {
		for x in 0 .. tile_width {
			i := (y * tile_width + x) * 4
			alpha := 96 + (x * 5 + y * 11) % 160
			pixels[i] = u8((x * 17) % (alpha + 1))
			pixels[i + 1] = u8((y * 23) % (alpha + 1))
			pixels[i + 2] = u8(((x + 2 * y) * 7) % (alpha + 1))
			pixels[i + 3] = u8(alpha)
		}
	}
	return pixels
}

// The leaf's rows of a whole-tile buffer, with marked row padding.
fn leaf_rows(tile []u8) []u8 {
	mut rows := []u8{len: leaf_pitch * leaf.height, init: 0xa5}
	for y in 0 .. leaf.height {
		source := ((leaf.y + y) * tile_width + leaf.x) * 4
		for i in 0 .. leaf.width * 4 {
			rows[y * leaf_pitch + i] = tile[source + i]
		}
	}
	return rows
}

fn leaf_shape() C.VoxGraphiteShape {
	mut shape := C.VoxGraphiteShape{}
	// Inside the leaf: 2 * 6.25 + 1 = 13.5 through 2 * 24.5 + 1 = 50.
	shape.matrix = [f32(2), 0, 1, 0, 1, 2, 0, 0, 1]!
	shape.rect = [f32(6.25), 7.5, 18.25, 26.25, 6, 6, 4, 3, 8, 8, 2, 5]!
	shape.fill = 1
	shape.anti_alias = 1
	shape.red = 35
	shape.green = 167
	shape.blue = 79
	shape.alpha = 200
	return shape
}

fn leaf_path(segments []f32) C.VoxGraphitePath {
	return C.VoxGraphitePath{
		matrix:        [f32(1), 0, 13, 0, 1, 9, 0, 0, 1]!
		segments:      segments.data
		segment_count: i32(segments.len / 12)
		even_odd:      1
		green:         255
		alpha:         150
	}
}

// Two contours with the same winding and curved corners from offset edges,
// so both antialiased and interior coverage reach the leaf's rows.
const leaf_segments = [
	f32(0), 2.5, 3.25, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	1, 38.25, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	1, 36, 27.5, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	1, 4, 25.75, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	0, 12, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	1, 26.5, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	1, 26.5, 19.5, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	1, 12, 19.5, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
]

fn assert_padding_kept(rows []u8) {
	for y in 0 .. leaf.height {
		end := (y + 1) * leaf_pitch
		assert rows[end - 12..end] == []u8{len: 12, init: 0xa5}, 'row ${y}'
	}
}

fn test_shape_regions_match_whole_tile_draws() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	for backdrop in [i32(1), 0] {
		for msaa in [i32(0), 1] {
			mut shape := leaf_shape()
			shape.force_msaa = msaa
			mut whole := tile_backdrop()
			assert draw(whole.data, tile_width, tile_height, tile_width * 4, backdrop, &shape) == 1
			mut rows := leaf_rows(tile_backdrop())
			assert draw_region(rows.data, leaf_pitch, leaf, backdrop, &shape) == 1
			assert rows == leaf_rows(whole), 'backdrop ${backdrop} msaa ${msaa}'
			assert rows != leaf_rows(tile_backdrop())
			assert_padding_kept(rows)
		}
	}
	// A stroked ring with an underlay uses several draws in one pass.
	mut ring := leaf_shape()
	ring.fill = 0
	ring.thickness = 1.5
	ring.rect = [f32(6.25), 7.5, 18.25, 26.25, 6, 6, 4, 4, 8, 8, 2, 2]!
	ring.has_float_color = 1
	ring.float_color = [f32(0.3), 0.5, 0.71, 0.9]!
	ring.has_underlay = 1
	ring.underlay_rect = [f32(7), 9, 16, 22, 3, 3, 3, 3, 3, 3, 3, 3]!
	ring.has_float_underlay_color = 1
	ring.underlay_float_color = [f32(0.9), 0.2, 0.1, 0.6]!
	mut whole := tile_backdrop()
	assert draw(whole.data, tile_width, tile_height, tile_width * 4, 1, &ring) == 1
	mut rows := leaf_rows(tile_backdrop())
	assert draw_region(rows.data, leaf_pitch, leaf, 1, &ring) == 1
	assert rows == leaf_rows(whole)
	assert_padding_kept(rows)
}

fn test_integral_rect_stroke_matches_gpu_region_pixels() {
	for scale in [f32(1), 2] {
		for samples in [i32(0), 1] {
			for start_x in [f32(7.5), 14.5] {
				shape := C.VoxGraphiteShape{
					matrix: [scale, 0, 2, 0, scale, 1, 0, 0, 1]!
					rect: [start_x / scale, 8.5 / scale, 37 / scale, 23 / scale, 0, 0, 0, 0, 0, 0, 0, 0]!
					thickness: 1 / scale
					anti_alias: 1
					force_msaa: samples
					red: 66
					green: 112
					blue: 162
					alpha: 255
				}
				mut whole := tile_backdrop()
				assert draw(whole.data, tile_width, tile_height, tile_width * 4, 1, &shape) == 1
				mut rows := leaf_rows(tile_backdrop())
				assert draw_integral_rect_stroke(rows.data, leaf_pitch, leaf, &shape)
				assert rows == leaf_rows(whole), 'scale ${scale}, multisampled ${samples}, left ${start_x}'
				assert rows != leaf_rows(tile_backdrop())
				assert_padding_kept(rows)
				mut actual := leaf_rows(tile_backdrop())
				assert draw_region(actual.data, leaf_pitch, leaf, 1, &shape) == 1
				assert actual == rows
			}
		}
	}
}

fn test_integral_rect_stroke_declines_fractional_and_rounded_coverage() {
	mut shape := C.VoxGraphiteShape{
		matrix: [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
		rect: [f32(13.25), 14.5, 31, 21, 0, 0, 0, 0, 0, 0, 0, 0]!
		thickness: 1
		anti_alias: 1
		alpha: 255
	}
	mut rows := leaf_rows(tile_backdrop())
	assert !draw_integral_rect_stroke(rows.data, leaf_pitch, leaf, &shape)
	shape.rect[0] = 13.5
	shape.rect[4], shape.rect[5] = 1.5, 1.5
	assert !draw_integral_rect_stroke(rows.data, leaf_pitch, leaf, &shape)
	assert rows == leaf_rows(tile_backdrop())
}

fn test_rectangular_shadow_uses_tile_coordinates_with_partial_transfers() {
	for radius in [f32(0), 4] {
		for samples in [i32(0), 1] {
			shape := C.VoxGraphiteShape{
				matrix: [f32(1), 0, .25, 0, 1, .5, 0, 0, 1]!
				rect: [f32(18), 9, 47, 24, 0, 0, 0, 0, 0, 0, 0, 0]!
				underlay_rect: [f32(20), 10, 43, 22, radius, radius, radius, radius, radius, radius, radius, radius]!
				fill: 10
				thickness: 9
				anti_alias: 1
				force_msaa: samples
				has_float_color: 1
				float_color: [f32(.16), .28, .72, .57]!
				has_filter_clip: 1
				filter_clip: [f32(11), 7, 56, 40]!
			}
			assert rectangular_shadow_supported(&shape)
			for backdrop in [i32(1), 0] {
				input := if backdrop != 0 { tile_backdrop() } else { []u8{len: tile_width * tile_height * 4} }
				mut whole := input.clone()
				mut rows := leaf_rows(input)
				assert draw(whole.data, tile_width, tile_height, tile_width * 4, backdrop, &shape) == 1
				assert draw_region(rows.data, leaf_pitch, leaf, backdrop, &shape) == 1
				assert rows == leaf_rows(whole)
				assert rows != leaf_rows(input)
				assert_padding_kept(rows)
			}
		}
	}
}

fn test_path_regions_match_whole_tile_draws() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	for backdrop in [i32(1), 0] {
		for multisampled in [false, true] {
			for stroke in [i32(0), 1] {
				mut path := leaf_path(leaf_segments)
				path.stroke = stroke
				path.stroke_width = 2.5
				path.miter_limit = 4
				mut whole := tile_backdrop()
				drawn := if multisampled {
					draw_multisampled_path(whole.data, tile_width, tile_height, tile_width * 4,
						backdrop, &path)
				} else {
					draw_path(whole.data, tile_width, tile_height, tile_width * 4, backdrop,
						&path)
				}
				assert drawn == 1
				mut rows := leaf_rows(tile_backdrop())
				assert draw_path_region(rows.data, leaf_pitch, leaf, backdrop, &path, multisampled) == 1
				assert rows == leaf_rows(whole), 'backdrop ${backdrop} msaa ${multisampled} stroke ${stroke}'
				assert rows != leaf_rows(tile_backdrop())
				assert_padding_kept(rows)
			}
		}
	}
}

fn test_svg_image_regions_match_whole_tile_draws() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	parent := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	viewport := [f32(0), 0, f32(tile_width), f32(tile_height)]!
	stops := [f32(1), 0.2, 0, 1, 0, 0, 0.4, 1, 0.5, 1]
	// A solid path and a dithered gradient, which depends on device coordinates.
	for gradient in [i32(0), 1] {
		mut path := leaf_path(leaf_segments)
		if gradient != 0 {
			path.gradient = 1
			path.gradient_points = [f32(2.5), 3, 38, 27, 0, 0]!
			path.gradient_matrix = [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
			path.stop_count = 2
			path.stops = stops.data
			path.opacity = 0.75
		}
		// Backdrop, forced MSAA and the hard document viewport.
		for flags in [i32(0), 1, 1 | 2, 1 | 4, 1 | 2 | 4] {
			mut whole := tile_backdrop()
			assert draw_svg_image(whole.data, tile_width, tile_height, tile_width * 4, flags,
				&path, 1, &parent[0], &viewport[0], unsafe { nil }) == 1
			mut rows := leaf_rows(tile_backdrop())
			assert draw_svg_image_region(rows.data, leaf_pitch, leaf, flags, &path, 1, &parent[0],
				&viewport[0], unsafe { nil }) == 1
			assert rows == leaf_rows(whole), 'gradient ${gradient} flags ${flags}'
			assert rows != leaf_rows(tile_backdrop())
			assert_padding_kept(rows)
		}
	}
}

fn test_shape_group_regions_match_whole_tile_draws() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	mut ring := leaf_shape()
	ring.fill = 0
	ring.thickness = 2
	ring.rect = [f32(7), 9, 16, 22, 3, 3, 3, 3, 3, 3, 3, 3]!
	ring.has_float_color = 1
	ring.float_color = [f32(0.8), 0.1, 0.3, 0.7]!
	for backdrop in [i32(1), 0] {
		for msaa in [i32(0), 1] {
			mut shapes := [leaf_shape(), ring]
			shapes[1].force_msaa = msaa
			mut whole := tile_backdrop()
			assert draw_shapes(whole.data, tile_width, tile_height, tile_width * 4, backdrop,
				shapes.data, i32(shapes.len)) == 1
			mut rows := leaf_rows(tile_backdrop())
			assert draw_shapes_region(rows.data, leaf_pitch, leaf, backdrop, shapes.data, i32(shapes.len)) == 1
			assert rows == leaf_rows(whole), 'backdrop ${backdrop} msaa ${msaa}'
			assert rows != leaf_rows(tile_backdrop())
			assert_padding_kept(rows)
		}
	}
}

fn test_unsupported_regions_leave_pixels_untouched() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	shape := leaf_shape()
	path := leaf_path(leaf_segments)
	identity := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	whole_viewport := [f32(0), 0, f32(tile_width), f32(tile_height)]!
	before := leaf_rows(tile_backdrop())
	for region in [
		SurfaceRegion{ ...leaf, x: tile_width - leaf.width + 1 },
		SurfaceRegion{ ...leaf, y: tile_height - leaf.height + 1 },
		SurfaceRegion{ ...leaf, x: -1 },
		SurfaceRegion{ ...leaf, width: 0 },
		SurfaceRegion{ ...leaf, surface_height: 0 },
	] {
		mut rows := before.clone()
		assert draw_region(rows.data, leaf_pitch, region, 1, &shape) == 0
		assert draw_shapes_region(rows.data, leaf_pitch, region, 1, &shape, 1) == 0
		assert draw_path_region(rows.data, leaf_pitch, region, 1, &path, false) == 0
		assert draw_svg_image_region(rows.data, leaf_pitch, region, 1, &path, 1, &identity[0],
			&whole_viewport[0], unsafe { nil }) == 0
		assert rows == before
	}
	mut rows := before.clone()
	// A pitch shorter than the region's row.
	assert draw_region(rows.data, leaf.width * 4 - 4, leaf, 1, &shape) == 0
	mut unknown := leaf_shape()
	unknown.fill = 99
	assert draw_region(rows.data, leaf_pitch, leaf, 1, &unknown) == 0
	assert rows == before
}

fn leaf_cache_hits() u64 {
	return C.vox_leaf_cache_counter(0)
}

fn test_leaf_cache_packed_payloads_preserve_exact_keys_and_pixels() {
	C.vox_leaf_cache_clear()
	defer { C.vox_leaf_cache_clear() }
	backdrop_offset := 9
	key := []u8{len: backdrop_offset + 16 * 1024 + 3, init: 0x82}
	mut other_key := key.clone()
	other_key[other_key.len - 1] = 0x83
	mut pixels := key[backdrop_offset..].clone()
	pixels[64] = 0x27
	pixels[pixels.len - 1] = 0x27
	other_pixels := []u8{len: pixels.len, init: 0xa6}
	mut output := []u8{len: pixels.len}
	key_bytes := u32(key.len)
	pixel_bytes := u32(pixels.len)
	for offset in [u32(backdrop_offset), u32(0)] {
		C.vox_leaf_cache_clear()
		C.vox_leaf_cache_store(7, key.data, key_bytes, pixels.data, pixel_bytes, pixel_bytes, 1, offset)
		logical_size := C.vox_leaf_cache_size()
		assert logical_size == u64(key.len + pixels.len)
		if offset != 0 {
			assert C.vox_leaf_cache_stored_size() < logical_size * 3 / 4
		} else {
			assert C.vox_leaf_cache_stored_size() == logical_size
		}
		assert C.vox_leaf_cache_fetch(7, key.data, key_bytes, output.data, pixel_bytes, pixel_bytes, 1) == 1
		assert output == pixels
		assert C.vox_leaf_cache_fetch(7, other_key.data, key_bytes, output.data, pixel_bytes, pixel_bytes, 1) == 0
		assert output == pixels
		// Equal hashes and lengths still require an exact match of both keys.
		// A result that changes the entire backdrop stays raw.
		original_stored := C.vox_leaf_cache_stored_size()
		C.vox_leaf_cache_store(7, other_key.data, key_bytes, other_pixels.data, pixel_bytes, pixel_bytes, 1, offset)
		assert C.vox_leaf_cache_size() == logical_size * 2
		assert C.vox_leaf_cache_stored_size() == original_stored + logical_size
		assert C.vox_leaf_cache_fetch(7, other_key.data, key_bytes, output.data, pixel_bytes, pixel_bytes, 1) == 1
		assert output == other_pixels
		C.vox_leaf_cache_store(7, key.data, key_bytes, other_pixels.data, pixel_bytes, pixel_bytes, 1, 0)
		assert C.vox_leaf_cache_size() == logical_size * 2
		assert C.vox_leaf_cache_stored_size() == logical_size * 2
		assert C.vox_leaf_cache_fetch(7, key.data, key_bytes, output.data, pixel_bytes, pixel_bytes, 1) == 1
		assert output == other_pixels
	}
	C.vox_leaf_cache_clear()
	assert C.vox_leaf_cache_size() == 0
	assert C.vox_leaf_cache_stored_size() == 0
}

fn test_leaf_cache_reads_and_writes_padded_rows_without_touching_padding() {
	if disable_leaf_cache { return }
	C.vox_leaf_cache_clear()
	defer { C.vox_leaf_cache_clear() }
	row_bytes := leaf.width * 4
	pitch := i32(row_bytes + 12)
	mut backdrop := []u8{len: int(pitch) * leaf.height, init: 0x25}
	mut key := new_leaf_cache_key(leaf_cache_shape, 0, backdrop.data, pitch, leaf, true)
	mut missed := backdrop.clone()
	assert !key.fetch(missed.data, pitch, leaf)
	assert missed == backdrop
	// A changed compression block can span a row boundary.
	mut result := backdrop.clone()
	result[row_bytes - 1] = 0x55
	result[pitch] = 0x56
	for y in 0 .. leaf.height {
		for x in row_bytes .. int(pitch) { result[y * int(pitch) + x] = 0xa5 }
	}
	key.store(result.data, pitch, leaf)
	if !retain_raw_leaf_cache {
		assert C.vox_leaf_cache_stored_size() < C.vox_leaf_cache_size()
	}
	mut hit := backdrop.clone()
	assert key.fetch(hit.data, pitch, leaf)
	mut tight := []u8{len: row_bytes * leaf.height, init: 0x25}
	mut tight_key := new_leaf_cache_key(leaf_cache_shape, 0, tight.data, i32(row_bytes), leaf, true)
	assert tight_key.fetch(tight.data, i32(row_bytes), leaf)
	for y in 0 .. leaf.height {
		start := y * int(pitch)
		assert hit[start..start + row_bytes] == result[start..start + row_bytes]
		assert hit[start + row_bytes..start + pitch] == backdrop[start + row_bytes..start + pitch]
		assert tight[y * row_bytes..(y + 1) * row_bytes] == result[start..start + row_bytes]
	}
	$if prealloc {
		if !leaf_cache_diagnostics {
			before := platform.thread_arena_usage().used
			for _ in 0 .. 128 {
				assert key.fetch(hit.data, pitch, leaf)
				key.store(result.data, pitch, leaf)
			}
			allocated := platform.thread_arena_usage().used - before
			if retain_padded_leaf_packing {
				assert allocated >= u64(256 * row_bytes * leaf.height)
			} else {
				assert allocated < 4096
			}
		}
	}
}

fn test_leaf_cache_skips_keys_that_cannot_fit_with_their_results() {
	if retain_uncacheable_leaf_keys || disable_leaf_cache { return }
	region := SurfaceRegion{
		surface_width: 256
		surface_height: 256
		width: 256
		height: 256
	}
	pitch := i32(region.width * 4)
	mut rows := []u8{len: int(pitch) * region.height}
	// The result fits by itself. A second copy for the backdrop leaves
	// no space for the descriptor.
	mut cached := new_leaf_cache_key(leaf_cache_shape, 0, rows.data, pitch, region, false)
	assert cached.enabled
	mut large := new_leaf_cache_key(leaf_cache_shape, 0, rows.data, pitch, region, true)
	assert !large.enabled
	assert large.bytes.cap == 0
	misses := C.vox_leaf_cache_counter(1)
	assert !large.fetch(rows.data, pitch, region)
	assert C.vox_leaf_cache_counter(1) == misses

	// A descriptor can make an initially cacheable result too large.
	cached.add(rows.data, rows.len)
	assert !cached.enabled
	assert !cached.fetch(rows.data, pitch, region)
	assert C.vox_leaf_cache_counter(1) == misses
}

fn test_identical_leaf_draws_reuse_their_result() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	C.vox_leaf_cache_clear()
	shape := leaf_shape()
	stores := C.vox_leaf_cache_counter(2)
	mut hits := leaf_cache_hits()
	mut first := leaf_rows(tile_backdrop())
	assert draw_region(first.data, leaf_pitch, leaf, 1, &shape) == 1
	assert C.vox_leaf_cache_counter(2) == stores + 1
	assert leaf_cache_hits() == hits
	// The same descriptor over the same backdrop copies the stored rows.
	mut second := leaf_rows(tile_backdrop())
	assert draw_region(second.data, leaf_pitch, leaf, 1, &shape) == 1
	assert leaf_cache_hits() == hits + 1
	assert second == first
	assert second != leaf_rows(tile_backdrop())
	assert_padding_kept(second)
	hits++
	// One changed backdrop byte, color, region or backdrop flag is another draw.
	mut other_backdrop := leaf_rows(tile_backdrop())
	other_backdrop[leaf_pitch * 20 + 81] ^= 0x10
	assert draw_region(other_backdrop.data, leaf_pitch, leaf, 1, &shape) == 1
	mut recolored := leaf_shape()
	recolored.red = 200
	mut recolored_rows := leaf_rows(tile_backdrop())
	assert draw_region(recolored_rows.data, leaf_pitch, leaf, 1, &recolored) == 1
	assert recolored_rows != first
	mut moved := leaf_rows(tile_backdrop())
	assert draw_region(moved.data, leaf_pitch, SurfaceRegion{ ...leaf, x: leaf.x + 1 }, 1, &shape) == 1
	mut cleared := leaf_rows(tile_backdrop())
	assert draw_region(cleared.data, leaf_pitch, leaf, 0, &shape) == 1
	assert cleared != first
	assert leaf_cache_hits() == hits
	// Without a backdrop the incoming rows are not an input.
	mut cleared_again := []u8{len: leaf_pitch * leaf.height, init: 0xa5}
	assert draw_region(cleared_again.data, leaf_pitch, leaf, 0, &shape) == 1
	assert leaf_cache_hits() == hits + 1
	assert cleared_again == cleared
}

fn test_cached_paths_follow_their_segment_data_not_its_address() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	C.vox_leaf_cache_clear()
	mut segments := leaf_segments.clone()
	path := leaf_path(segments)
	mut hits := leaf_cache_hits()
	mut first := leaf_rows(tile_backdrop())
	assert draw_path_region(first.data, leaf_pitch, leaf, 1, &path, false) == 1
	// A copy of the segments at another address is the same path.
	copied := leaf_segments.clone()
	same_path := leaf_path(copied)
	mut second := leaf_rows(tile_backdrop())
	assert draw_path_region(second.data, leaf_pitch, leaf, 1, &same_path, false) == 1
	assert leaf_cache_hits() == hits + 1
	assert second == first
	hits++
	// Other coordinates at the first address are another path.
	segments[13] += 1.5
	mut changed := leaf_rows(tile_backdrop())
	assert draw_path_region(changed.data, leaf_pitch, leaf, 1, &path, false) == 1
	assert leaf_cache_hits() == hits
	assert changed != first
	// The multisampled pass is a different draw of the same descriptor.
	mut multisampled := leaf_rows(tile_backdrop())
	assert draw_path_region(multisampled.data, leaf_pitch, leaf, 1, &same_path, true) == 1
	assert leaf_cache_hits() == hits
	// SVG images are keyed by their paths, matrices and flags as well.
	parent := [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	viewport := [f32(0), 0, f32(tile_width), f32(tile_height)]!
	mut image := leaf_rows(tile_backdrop())
	assert draw_svg_image_region(image.data, leaf_pitch, leaf, 1 | 4, &same_path, 1, &parent[0],
		&viewport[0], unsafe { nil }) == 1
	mut image_again := leaf_rows(tile_backdrop())
	assert draw_svg_image_region(image_again.data, leaf_pitch, leaf, 1 | 4, &same_path, 1, &parent[0],
		&viewport[0], unsafe { nil }) == 1
	assert leaf_cache_hits() == hits + 1
	assert image_again == image
	// A viewport that ends inside the path clips it.
	narrower := [f32(0), 0, 30, f32(tile_height)]!
	mut clipped := leaf_rows(tile_backdrop())
	assert draw_svg_image_region(clipped.data, leaf_pitch, leaf, 1 | 4, &same_path, 1, &parent[0],
		&narrower[0], unsafe { nil }) == 1
	assert leaf_cache_hits() == hits + 1
	assert clipped != image
}

fn test_cached_shape_groups_match_uncached_whole_tile_draws() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	C.vox_leaf_cache_clear()
	mut ring := leaf_shape()
	ring.fill = 0
	ring.thickness = 2
	ring.rect = [f32(7), 9, 16, 22, 3, 3, 3, 3, 3, 3, 3, 3]!
	shapes := [leaf_shape(), ring]
	mut whole := tile_backdrop()
	assert draw_shapes(whole.data, tile_width, tile_height, tile_width * 4, 1, shapes.data, i32(shapes.len)) == 1
	hits := leaf_cache_hits()
	for round in 0 .. 3 {
		mut rows := leaf_rows(tile_backdrop())
		assert draw_shapes_region(rows.data, leaf_pitch, leaf, 1, shapes.data, i32(shapes.len)) == 1
		assert rows == leaf_rows(whole), 'round ${round}'
		assert_padding_kept(rows)
	}
	assert leaf_cache_hits() == hits + 2
	// A group of one shape is not the lone shape's draw.
	mut lone := leaf_rows(tile_backdrop())
	assert draw_shapes_region(lone.data, leaf_pitch, leaf, 1, shapes.data, 1) == 1
	assert leaf_cache_hits() == hits + 2
}

fn test_identical_whole_svg_image_draws_reuse_their_result() {
	context() or {
		eprintln('skipping: ${err}')
		return
	}
	C.vox_leaf_cache_clear()
	path := leaf_path(leaf_segments)
	parent := [f32(1), 0, 0.25, 0, 1, 0.5, 0, 0, 1]!
	viewport := [f32(0), 0, f32(tile_width), f32(tile_height)]!
	flags := i32(1 | 2 | 4)
	mut hits := leaf_cache_hits()
	mut first := tile_backdrop()
	assert draw_svg_image(first.data, tile_width, tile_height, tile_width * 4, flags, &path, 1,
		&parent[0], &viewport[0], unsafe { nil }) == 1
	assert leaf_cache_hits() == hits
	// The same image at the same sub-pixel offset over the same backdrop.
	copied := leaf_segments.clone()
	same_path := leaf_path(copied)
	mut second := tile_backdrop()
	assert draw_svg_image(second.data, tile_width, tile_height, tile_width * 4, flags, &same_path,
		1, &parent[0], &viewport[0], unsafe { nil }) == 1
	assert leaf_cache_hits() == hits + 1
	assert second == first
	assert second != tile_backdrop()
	hits++
	// Another sub-pixel offset, backdrop byte, flag set or region kind is another draw.
	shifted := [f32(1), 0, 0.5, 0, 1, 0.5, 0, 0, 1]!
	mut moved := tile_backdrop()
	assert draw_svg_image(moved.data, tile_width, tile_height, tile_width * 4, flags, &path, 1,
		&shifted[0], &viewport[0], unsafe { nil }) == 1
	assert moved != first
	mut other_backdrop := tile_backdrop()
	other_backdrop[tile_width * 4 * 20 + 81] ^= 0x10
	assert draw_svg_image(other_backdrop.data, tile_width, tile_height, tile_width * 4, flags, &path,
		1, &parent[0], &viewport[0], unsafe { nil }) == 1
	mut single_sampled := tile_backdrop()
	assert draw_svg_image(single_sampled.data, tile_width, tile_height, tile_width * 4, 1 | 4, &path,
		1, &parent[0], &viewport[0], unsafe { nil }) == 1
	whole := SurfaceRegion{
		surface_width:  tile_width
		surface_height: tile_height
		width:          tile_width
		height:         tile_height
	}
	mut region := tile_backdrop()
	assert draw_svg_image_region(region.data, tile_width * 4, whole, flags, &path, 1, &parent[0],
		&viewport[0], unsafe { nil }) == 1
	assert region == first
	assert leaf_cache_hits() == hits
	// Stored rows equal a fresh GPU draw.
	C.vox_leaf_cache_clear()
	mut fresh := tile_backdrop()
	assert draw_svg_image(fresh.data, tile_width, tile_height, tile_width * 4, flags, &path, 1,
		&parent[0], &viewport[0], unsafe { nil }) == 1
	assert fresh == first
}

fn test_partial_border_transfers_match_whole_tile_and_preserve_backdrop_padding() {
	for scale in [f32(1), 2] {
		for msaa in [i32(0), 1] {
			mut shape := C.VoxGraphiteShape{
				matrix: [scale, 0, 0, 0, scale, -50, 0, 0, 1]!
				rect: [f32(14) / scale, 0, 40 / scale, 120, 5, 5, 0, 0, 0, 0, 5, 5]!
				fill: 8
				border_widths: [f32(1), 0, 0, 1]!
				anti_alias: 1
				force_msaa: msaa
				red: 151
				green: 151
				blue: 159
				alpha: 31
			}
			assert partial_border_transfer(leaf, &shape).width < leaf.width
			mut whole := tile_backdrop()
			assert draw(whole.data, tile_width, tile_height, tile_width * 4, 1, &shape) == 1
			mut rows := leaf_rows(tile_backdrop())
			assert draw_region(rows.data, leaf_pitch, leaf, 1, &shape) == 1
			assert rows == leaf_rows(whole)
			shape.matrix[5] = 6
			assert partial_border_transfer(leaf, &shape) == leaf
			shape.matrix[5] = -50
			shape.border_widths[1] = 1
			assert partial_border_transfer(leaf, &shape) == leaf
			shape.border_widths[1] = 0
			shape.matrix[2] = 0.5
			assert partial_border_transfer(leaf, &shape) == leaf
		}
	}
}

fn test_partial_border_on_wide_tile_matches_full_draw_with_translucent_backdrop() {
	for scale in [f32(1), 2] {
		for msaa in [i32(0), 1] {
			shape := C.VoxGraphiteShape{
				matrix: [scale, 0, 0, 0, scale, -50, 0, 0, 1]!
				rect: [f32(14) / scale, 0, 303, 768, 12, 12, 0, 0, 0, 0, 0, 0]!
				fill: 8
				border_widths: [f32(1), 0, 0, 1]!
				anti_alias: 1
				force_msaa: msaa
				red: 151
				green: 151
				blue: 159
				alpha: 31
			}
			region := SurfaceRegion{...leaf, surface_width: 1280}
			assert partial_border_transfer(region, &shape).width < region.width
			mut whole := []u8{len: 1280 * tile_height * 4}
			mut rows := leaf_rows(tile_backdrop())
			for y in 0 .. leaf.height {
				offset := ((leaf.y + y) * 1280 + leaf.x) * 4
				for x in 0 .. leaf.width * 4 { whole[offset + x] = rows[y * leaf_pitch + x] }
			}
			assert draw(whole.data, 1280, tile_height, 1280 * 4, 1, &shape) == 1
			assert draw_region(rows.data, leaf_pitch, region, 1, &shape) == 1
			for y in 0 .. leaf.height {
				offset := ((leaf.y + y) * 1280 + leaf.x) * 4
				for x in 0 .. leaf.width * 4 { assert rows[y * leaf_pitch + x] == whole[offset + x] }
			}
			assert_padding_kept(rows)
		}
	}
}

fn test_whole_path_cache_distinguishes_samples_backdrops_and_geometry() {
	mut ctx := context() or { panic(err) }
	C.vox_leaf_cache_clear()
	mut segments := leaf_segments.clone()
	path := leaf_path(segments)
	pitch := i32(tile_width * 4)
	for msaa in [false, true] {
		for background in [i32(0), 1] {
			mut expected := tile_backdrop()
			assert draw_path_with_context(mut ctx, expected.data, tile_width, tile_height,
				pitch, background, &path, msaa) == 1
			hits := leaf_cache_hits()
			for attempt in 0 .. 2 {
				mut actual := tile_backdrop()
				assert draw_path_pixels(actual.data, tile_width, tile_height, pitch,
					background, &path, msaa) == 1
				assert actual == expected
				if !uncached_whole_paths { assert leaf_cache_hits() == hits + u64(attempt) }
			}
		}
	}
	hits := leaf_cache_hits()
	mut changed := tile_backdrop()
	changed[3] ^= 1
	assert draw_path_pixels(changed.data, tile_width, tile_height, pitch, 1, &path, true) == 1
	segments[13] += 1.5
	mut fresh := tile_backdrop()
	assert draw_path_pixels(fresh.data, tile_width, tile_height, pitch, 1, &path, true) == 1
	assert leaf_cache_hits() == hits
}
