module ggshape

$if !macos {
	$compile_error('The gg.canvas browser adapters currently require macOS')
}

import gg.canvas

// draw_path implements vox_graphite_draw_path_pixels() for supported
// descriptors like the backend's draw_path_on_canvas(): it fills the path
// over BGRA8 premultiplied pixels (or transparency without a background) and
// returns 1, or returns 0 without touching the pixels. It runs only on the
// main thread.
pub fn draw_path(pixels &u8, width i32, height i32, pitch i32, has_background i32, path &C.VoxGraphitePath) i32 {
	result := draw_path_pixels(pixels, width, height, pitch, has_background, path, false)
	if diagnostics && path != unsafe { nil } {
		eprintln('VOX_GG path stroke=${path.stroke} non_scaling=${path.non_scaling_stroke} gradient=${path.gradient} even_odd=${path.even_odd} drawn=${result}')
	}
	return result
}

// A leaf in a multisampled picture retains that pass even when the path itself
// is an analytic oval or rectangle and would not request MSAA on its own.
pub fn draw_multisampled_path(pixels &u8, width i32, height i32, pitch i32,
	has_background i32, path &C.VoxGraphitePath) i32 {
	return draw_path_pixels(pixels, width, height, pitch, has_background, path, true)
}

fn draw_path_pixels(pixels &u8, width i32, height i32, pitch i32, has_background i32, path &C.VoxGraphitePath, multisampled bool) i32 {
	if !path_pixels_supported(pixels, width, height, pitch, path) || C.pthread_main_np() == 0 {
		return 0
	}
	mut ctx := context() or { return 0 }
	return draw_supported_path(mut ctx, pixels, width, height, pitch, has_background, path, multisampled)
}

// The flags of vox_graphite_draw_svg_image_pixels().
pub const svg_backdrop = 1
pub const svg_force_msaa = 2
// Scalar document batches clip their conservative viewport without edge AA.
pub const svg_hard_viewport = 4
// Inline SVG shares the parent's samples. A rounded background image
// still needs its own layer before the rounded boundary is applied.
pub const svg_direct_clip = 8
// An SVG opacity group resolves its paths together even with a rectangular
// viewport. Apply ancestor clips to the resulting image on restore.
pub const svg_isolated = 16

// draw_svg_image implements vox_graphite_draw_svg_image_pixels() like the
// backend's draw_svg_image_pixels(): the descriptors drawn after the SVG
// image's parent matrix and clipped to its viewport (and drawn in a layer
// inside its rounded clip), over the pixels with VOX_GRAPHITE_SVG_BACKDROP
// (or transparency), in a pass that is multisampled with
// VOX_GRAPHITE_SVG_FORCE_MSAA. Descriptors gg.canvas cannot reproduce return
// 0 without touching the pixels. It runs only on the main thread.
pub fn draw_svg_image(pixels &u8, width i32, height i32, pitch i32, flags i32, paths &C.VoxGraphitePath, count i32, parent &f32, viewport &f32, clips [][12]f32) i32 {
	result := draw_svg_image_pixels(pixels, width, height, pitch, flags, paths, count, parent,
		viewport, clips)
	if diagnostics {
		eprintln('VOX_GG svg paths=${count} rounded=${clips.len} drawn=${result}')
	}
	return result
}

fn draw_svg_image_pixels(pixels &u8, width i32, height i32, pitch i32, flags i32, paths &C.VoxGraphitePath, count i32, parent &f32, viewport &f32, clips [][12]f32) i32 {
	if pixels == unsafe { nil } || paths == unsafe { nil } || parent == unsafe { nil }
		|| viewport == unsafe { nil } || count <= 0
		|| count > 65536 || width <= 0 || height <= 0 || pitch < width * 4
		|| C.pthread_main_np() == 0 {
		return 0
	}
	if !svg_batch_supported(paths, count, flags) { return 0 }
	// Repeated icons, such as a list's vote arrows, reach here with the same
	// size, backdrop, descriptors and sub-pixel matrix. Each GPU draw then
	// blocks on its own read-back; an identical earlier draw supplies the rows.
	region := SurfaceRegion{
		surface_width:  int(width)
		surface_height: int(height)
		width:          int(width)
		height:         int(height)
	}
	mut key := if retain_uncached_whole_svg_images {
		LeafCacheKey{}
	} else {
		new_leaf_cache_key(leaf_cache_whole_svg_image, flags, pixels, pitch, region, flags & svg_backdrop != 0)
	}
	key.add_i32(count)
	for index in 0 .. int(count) {
		key.add_path(unsafe { &paths[index] })
	}
	key.add_floats(parent, 9)
	key.add_floats(viewport, 4)
	key.add_floats(clips.data, clips.len * 12)
	if key.fetch(pixels, pitch, region) { return 1 }
	mut ctx := context() or { return 0 }
	mut target := ctx.new_document_leaf_surface(int(width), int(height), 1) or { return 0 }
	defer {
		target.release_document_leaf_surface()
	}
	if flags & svg_backdrop != 0 {
		target.write_pixels(pixels, int(pitch)) or { return 0 }
	} else {
		target.clear(canvas.Color4f{})
	}
	record_svg_image(mut target, flags, paths, count, parent, viewport, clips) or { return 0 }
	target.read_pixels(pixels, int(pitch)) or { return 0 }
	key.store(pixels, pitch, region)
	return 1
}

// Validate the entire batch before fetching cached pixels or opening layers.
// A child must end no later than its enclosing layer, and a standalone
// opener must cover at least one actual paint.
fn svg_batch_supported(paths &C.VoxGraphitePath, count i32, flags i32) bool {
	mut ends := []int{}
	for index in 0 .. int(count) {
		path := unsafe { &paths[index] }
		if path.layer_count != 0 {
			limit := if ends.len > 0 { ends.last() } else { int(count) }
			if flags & svg_isolated == 0 || ends.len >= C.VOX_SVG_BATCH_MAX_LAYERS
				|| path.layer_count < 1 || path.layer_count > limit - index
				|| !(path.layer_opacity > 0 && path.layer_opacity <= 1) { return false }
			ends << index + path.layer_count
			if path.segment_count == 0 {
				if path.layer_count < 2 || path.segments != unsafe { nil }
					|| path.dash_count != 0 || path.gradient != 0 { return false }
				continue
			}
		}
		if !path_supported(path) { return false }
		for ends.len > 0 && ends.last() == index + 1 { ends.pop() }
	}
	return ends.len == 0
}

struct SVGOpacityLayer {
	end     int
	opacity f32
}

// Gradient dithering uses layer-local coordinates. The conservative viewport
// includes padding for antialiasing, which must not move a fill layer's origin.
// A stroke can extend beyond the path bounds, so keep its full viewport.
fn svg_gradient_layer_bounds(paths &C.VoxGraphitePath, count i32) ?canvas.Rect {
	mut gradient := false
	for i in 0 .. int(count) {
		path := unsafe { &paths[i] }
		if path.stroke != 0 { return none }
		gradient = gradient || path.gradient != 0
	}
	if !gradient { return none }
	mut bounds := canvas.Rect{}
	mut has_ink := false
	for i in 0 .. int(count) {
		path := unsafe { &paths[i] }
		if path.segment_count == 0 { continue }
		transform := canvas.Transform.new(canvas.Matrix.values(path.matrix))
		if !transform.valid() { return none }
		geometry := path_from_segments(path.segments, int(path.segment_count), path.even_odd != 0)
		ink := transform.map_rect(geometry.bounds())
		if !ink.is_finite() { return none }
		if ink.is_empty_negative_or_nan() { continue }
		bounds = if has_ink { bounds.join(ink) } else { ink }
		has_ink = true
	}
	if !has_ink { return none }
	return bounds
}

// record_svg_image adds an SVG image's draws to a surface that already holds
// its backdrop: the pass's sample count, the parent matrix, the viewport and
// rounded clips, and each descriptor.
fn record_svg_image(mut target canvas.GpuSurface, flags i32, paths &C.VoxGraphitePath, count i32, parent &f32, viewport &f32, clips [][12]f32) ! {
	if flags & svg_force_msaa != 0 {
		target.draw_msaa_trigger()
	}
	mut parent_values := [9]f32{}
	for i in 0 .. 9 {
		parent_values[i] = unsafe { parent[i] }
	}
	parent_matrix := canvas.Matrix.values(parent_values)
	target.set_matrix(parent_matrix)
	v := unsafe { [viewport[0], viewport[1], viewport[2], viewport[3]] }
	target.clip_rect(canvas.Rect.xywh(v[0], v[1], v[2], v[3]), .intersect, flags & svg_hard_viewport == 0)!
	for clip in clips {
		target.clip_rrect(rounded_rect(clip), .intersect, true)!
	}
	layered := flags & svg_isolated != 0 || (clips.len > 0 && flags & svg_direct_clip == 0)
	if flags & svg_isolated != 0 {
		target.save_layer(svg_gradient_layer_bounds(paths, count))!
	} else if layered {
		target.save_layer(none)!
	}
	mut layers := []SVGOpacityLayer{}
	for index in 0 .. int(count) {
		path := unsafe { &paths[index] }
		if path.layer_count != 0 {
			layers << SVGOpacityLayer{index + path.layer_count, path.layer_opacity}
			target.save_layer(none)!
			if path.segment_count == 0 { continue }
		}
		draw_descriptor(mut target, path, parent_matrix, none)!
		for layers.len > 0 && layers.last().end == index + 1 {
			target.restore_document_opacity(layers.pop().opacity)!
		}
	}
	if layered { target.restore() }
}
