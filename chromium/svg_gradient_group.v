module main

import layout
import math
import painting

// Adjacent fills and strokes must retain multisample coverage until the
// last paint. Resolving each path separately exposes the background at seams.
fn chromium_svg_batch_paint_supported(command &layout.PaintCommand, opacity f64) bool {
	if command.kind != 'draw_svg_path' || command.opacity != command.group_opacity
		|| command.group_opacity != opacity || command.blur != 0 || command.outer_shadow
		|| command.scrollbar_axis != '' || command.svg_data == unsafe { nil }
		|| command.clip_outs.len != 0 || command.recording_clip != none {
		return false
	}
	data := command.svg_data
	if data.path_data.len < layout.compatibility_clip_path_segment_stride
		|| data.fill_pattern != none || data.stroke_pattern != none {
		return false
	}
	gradient_fill := data.has_gradient_fill()
	gradient_stroke := data.has_gradient_stroke()
	if (data.svg_gradient_data != none && !gradient_fill && !gradient_stroke)
		|| (gradient_fill && command.color != '') || (gradient_stroke && command.stroke_color != '') {
		return false
	}
	if command.stroke_color != '' || gradient_stroke {
		if !(command.stroke_width > 0) || data.stroke_dasharray.len % 2 != 0 { return false }
		if data.non_scaling_stroke {
			// The batch cancels this matrix after mapping the centerline.
			// Reject transforms that collapse at descriptor precision.
			m := multiply_paint_transforms(command.transform, data.path_transform)
			if !m.all(math.is_finite(f64(f32(it))))
				|| f64(f32(m[0])) * f64(f32(m[3])) == f64(f32(m[1])) * f64(f32(m[2])) {
				return false
			}
		}
	} else if (command.color == '' && !gradient_fill) || data.stroke_dasharray.len != 0 {
		return false
	}
	return chromium_svg_batch_clips(command) != none
}

// The viewport already intersects rectangular ancestors. Keep each distinct
// rounded boundary in parent space, in the order it clips the path.
fn chromium_svg_batch_clips(command &layout.PaintCommand) ?[][12]f32 {
	mut rounded := [][12]f32{}
	if !chromium_shared_recording_clips_supported(command) { return none }
	if command.clip_list == unsafe { nil } { return rounded }
	for clip in command.clip_list.items {
		m := normalized_paint_transform(clip.transform)
		if m[1] != 0 || m[2] != 0 { return none }
		if clip.corner_radii == layout.BoxRadii{} { continue }
		if m[0] <= 0 || m[3] <= 0 { return none }
		r := clip.corner_radii
		rect := clip.rect
		mapped := [f32(rect.x * m[0] + m[4]), f32(rect.y * m[3] + m[5]),
			f32(rect.width * m[0]), f32(rect.height * m[3]),
			f32(r.top_left.x * m[0]), f32(r.top_left.y * m[3]),
			f32(r.top_right.x * m[0]), f32(r.top_right.y * m[3]),
			f32(r.bottom_right.x * m[0]), f32(r.bottom_right.y * m[3]),
			f32(r.bottom_left.x * m[0]), f32(r.bottom_left.y * m[3])]!
		if mapped[2] <= 0 || mapped[3] <= 0 || !mapped.all(math.is_finite(f64(it))) {
			return none
		}
		if rounded.len == 0 || rounded.last() != mapped {
			rounded << mapped
		}
	}
	return rounded
}

// A single retained path can require two paints, which share group opacity.
fn chromium_svg_batch_has_both_paints(command &layout.PaintCommand) bool {
	return (command.stroke_color != '' || command.svg_data.has_gradient_stroke())
		&& (command.color != '' || command.svg_data.has_gradient_fill())
}

// Entering an effect can copy the clip list. Compare the resulting
// boundaries when the retained lists differ.
fn chromium_svg_same_fill_clip(a &layout.PaintCommand, b &layout.PaintCommand) bool {
	if a.has_clip != b.has_clip || a.clip_x != b.clip_x || a.clip_y != b.clip_y
		|| a.clip_width != b.clip_width || a.clip_height != b.clip_height { return false }
	if voidptr(a.clip_list) == voidptr(b.clip_list) { return true }
	left := chromium_svg_batch_clips(a) or { return false }
	right := chromium_svg_batch_clips(b) or { return false }
	return left == right
}

// A non-scaling stroke resolves on its own surface even when it is
// the only paint. Multiple paints must composite before applying alpha.
fn chromium_svg_needs_child_layer(commands []layout.PaintCommand, start int) bool {
	if start + 2 >= commands.len || commands[start + 2].kind != 'end_css_effect_layer' {
		return true
	}
	inner := &commands[start + 1]
	return chromium_svg_batch_has_both_paints(inner) || (inner.svg_data.non_scaling_stroke
		&& (inner.stroke_color != '' || inner.svg_data.has_gradient_stroke()))
}

// A single SVG graphics paint can absorb the scope's opacity. CSS opacity
// on an outer viewport and multi-paint groups still need their own surface.
fn chromium_svg_foldable_fill(commands []layout.PaintCommand, layers []int, start int,
	parent_opacity f64) bool {
	if start < 0 || start + 2 >= commands.len || layers.len != commands.len
		|| commands[start + 2].kind != 'end_css_effect_layer'
		|| layers[start] != layers[start + 1] || layers[start] != layers[start + 2] { return false }
	opening := &commands[start]
	layer := normal_opacity_paint_layer(opening) or { return false }
	closing := commands[start + 2].visual_layer_data or { return false }
	inner := &commands[start + 1]
	return layer.svg_graphics_opacity && closing.kind == layer.kind && closing.scope_id == layer.scope_id
		&& chromium_svg_batch_paint_supported(inner, parent_opacity * layer.opacity)
		&& !chromium_svg_needs_child_layer(commands, start)
		&& chromium_svg_opacity_clip_contains_fill(opening, inner)
}

const svg_scope_search_limit = 256

struct ChromiumSVGScope {
	opening int
	opacity f64
}

// Leave the parent boundaries to native replay. All the descendants must
// share its raster layer and one clip, applied after resolving the children.
fn chromium_svg_nested_group_end(commands []layout.PaintCommand, layers []int, start int) int {
	if start <= 0 || start >= commands.len || layers.len != commands.len { return start }
	parent := normal_opacity_paint_layer(&commands[start - 1]) or { return start }
	if !parent.svg_graphics_opacity { return start }
	mut stack := []ChromiumSVGScope{}
	mut first := -1
	mut split := false
	for i in start .. math.min(commands.len, start + svg_scope_search_limit) {
		if layers[i] != layers[start - 1] { return start }
		command := &commands[i]
		opacity := if stack.len == 0 { parent.opacity } else { stack.last().opacity }
		match command.kind {
			'begin_css_effect_layer' {
				if stack.len >= C.VOX_SVG_BATCH_MAX_LAYERS { return start }
				scope := normal_opacity_paint_layer(command) or { return start }
				if !scope.svg_graphics_opacity || f32(scope.opacity) <= 0 { return start }
				stack << ChromiumSVGScope{i, opacity * scope.opacity}
			}
			'end_css_effect_layer' {
				closing := command.visual_layer_data or { return start }
				open_index := if stack.len == 0 { start - 1 } else { stack.last().opening }
				opening := commands[open_index].visual_layer_data or { return start }
				if closing.kind != opening.kind || closing.scope_id != opening.scope_id { return start }
				if stack.len == 0 {
					return if split { i } else { start }
				}
				if i == open_index + 1 { return start }
				stack.pop()
				// Only an isolated child with siblings splits its parent's paints.
				// The split may be inside a chain of single-child wrappers.
				if commands[open_index - 1].kind != 'begin_css_effect_layer'
					|| (i + 1 < commands.len && commands[i + 1].kind != 'end_css_effect_layer') {
					split = split || chromium_svg_needs_child_layer(commands, open_index)
				}
			}
			'draw_svg_path' {
				if !chromium_svg_batch_paint_supported(command, opacity) { return start }
				if first < 0 {
					if !chromium_svg_opacity_clip_contains_fill(&commands[start - 1], command) {
						return start
					}
					first = i
				} else if !chromium_svg_same_fill_clip(&commands[first], command) {
					return start
				}
				// Check each new scope once, even if several open on this paint.
				for j := i - 1; j >= start && commands[j].kind == 'begin_css_effect_layer'; j-- {
					if !chromium_svg_opacity_clip_contains_fill(&commands[j], command) { return start }
				}
			}
			else { return start }
		}
	}
	return start
}

fn chromium_svg_first_path(commands []layout.PaintCommand, start int, end int) int {
	mut index := start
	for index < end && commands[index].kind == 'begin_css_effect_layer' {
		index++
	}
	return index
}

// The native layer stack applies the enclosing opacity after the paths
// resolve. Check that we stay inside the same graphics surface throughout.
fn chromium_svg_balanced_run(commands []layout.PaintCommand, layers []int, start int, end int,
	expected f64) bool {
	if end >= commands.len || layers[end] != layers[start]
		|| commands[end].kind !in ['begin_css_effect_layer', 'end_css_effect_layer'] {
		return false
	}
	// Common case: the run fills a single opacity layer.
	if opening := normal_opacity_paint_layer(&commands[start - 1]) {
		if !opening.svg_graphics_opacity { return false }
		if opening.opacity == expected && commands[end].kind == 'end_css_effect_layer' {
			closing := commands[end].visual_layer_data or { return false }
			return closing.kind == opening.kind && closing.scope_id == opening.scope_id
		}
	}
	// A nested surface can split the parent's paths. Look past completed
	// siblings to find the outer group. Limit work on either side of the run.
	mut depth := 0
	mut outer := -1
	for i := start - 1; i >= 0 && start - i <= svg_scope_search_limit; i-- {
		if layers[i] != layers[start] { break }
		match commands[i].kind {
			'end_css_effect_layer' { depth++ }
			'begin_css_effect_layer' {
				if depth > 0 {
					depth--
				} else {
					layer := normal_opacity_paint_layer(&commands[i]) or { break }
					if !layer.svg_graphics_opacity { break }
					outer = i
				}
			}
			'draw_svg_path' {}
			else { break }
		}
	}
	if outer < 0 { return false }
	// Check paired boundaries and multiply the open groups in paint order.
	mut stack := []int{}
	mut nested := false
	for i in outer .. math.min(commands.len, end + svg_scope_search_limit) {
		if layers[i] != layers[start] { return false }
		if i == start {
			mut opacity := 1.0
			for opening in stack {
				opacity *= commands[opening].visual_layer().opacity
			}
			if opacity != expected { return false }
		}
		match commands[i].kind {
			'begin_css_effect_layer' {
				layer := normal_opacity_paint_layer(&commands[i]) or { return false }
				if !layer.svg_graphics_opacity { return false }
				nested = nested || stack.len > 0
				stack << i
			}
			'end_css_effect_layer' {
				closing := commands[i].visual_layer_data or { return false }
				if stack.len == 0 { return false }
				opening := commands[stack.pop()].visual_layer()
				if closing.kind != opening.kind || closing.scope_id != opening.scope_id {
					return false
				}
				if stack.len == 0 {
					return nested && i >= end
				}
			}
			'draw_svg_path' {}
			else { return false }
		}
	}
	return false
}

// Return the original command boundary, including any folded scopes. This
// keeps culling synchronized without copying the retained paint commands.
fn chromium_svg_fill_run_end(commands []layout.PaintCommand, layers []int, start int) int {
	if start < 0 || start >= commands.len || layers.len != commands.len { return start }
	mut opacity := 1.0
	if commands[start].kind == 'draw_svg_path' && commands[start].group_opacity != 1 {
		// A path can begin a run immediately inside a group or resume its
		// parent after a nested group. Verify this alpha before accepting it.
		if start == 0 || layers[start - 1] != layers[start]
			|| commands[start - 1].kind !in ['begin_css_effect_layer', 'end_css_effect_layer'] {
			return start
		}
		opacity = commands[start].group_opacity
		if !(opacity > 0 && opacity < 1) { return start }
	} else if start > 0 && commands[start].kind == 'begin_css_effect_layer'
		&& commands[start - 1].kind == 'begin_css_effect_layer' {
		if layers[start - 1] != layers[start] { return start }
		layer := normal_opacity_paint_layer(&commands[start - 1]) or { return start }
		if !layer.svg_graphics_opacity { return start }
		opacity = layer.opacity
	}
	mut end := start
	mut first := start
	mut count := 0
	mut has_gradient := false
	mut has_stroke := false
	mut folded := false
	for end < commands.len && count < 32768 && layers[end] == layers[start] {
		wrapped := commands[end].kind == 'begin_css_effect_layer'
		if wrapped {
			if !chromium_svg_foldable_fill(commands, layers, end, opacity) { break }
		} else if !chromium_svg_batch_paint_supported(&commands[end], opacity) {
			break
		}
		index := if wrapped { end + 1 } else { end }
		if count == 0 {
			first = index
		} else if !chromium_svg_same_fill_clip(&commands[first], &commands[index]) {
			break
		}
		folded = folded || wrapped
		has_stroke = has_stroke || commands[index].stroke_color != ''
			|| commands[index].svg_data.has_gradient_stroke()
		has_gradient = has_gradient || commands[index].svg_data.svg_gradient_data != none
		end += if wrapped { 3 } else { 1 }
		count++
	}
	if count == 0 { return start }
	// Even an isolated stroke between layer boundaries needs the group's
	// sample grid. Its opacity stays on the open surface.
	if opacity != 1 {
		return if chromium_svg_balanced_run(commands, layers, start, end, opacity) { end } else { start }
	}
	// An isolated gradient still needs the tile's sample grid and dither,
	// including when an opacity surface separates it from the next stroke.
	if has_gradient { return end }
	// A single paint at a raster boundary also needs its rounded clip
	// applied before sample resolve, just like a multi-path batch.
	if commands[first].clip_list != unsafe { nil }
		&& commands[first].clip_list.items.any(it.corner_radii != layout.BoxRadii{}) { return end }
	if count > 1 && (folded || has_stroke) { return end }
	if has_stroke && (commands[first].svg_data.non_scaling_stroke
		|| chromium_svg_batch_has_both_paints(&commands[first])) { return end }
	return start
}

fn chromium_svg_gradient_stops(gradient painting.SVGGradientPaintStyle) []f32 {
	if gradient.color_stops.len == 0 { return []f32{} }
	mut stops := []f32{cap: math.max(2, gradient.color_stops.len) * 5}
	for index in 0 .. math.max(2, gradient.color_stops.len) {
		stop := gradient.color_stops[math.min(index, gradient.color_stops.len - 1)]
		stops << f32(stop.color.r) / 255
		stops << f32(stop.color.g) / 255
		stops << f32(stop.color.b) / 255
		stops << f32(stop.color.a) / 255
		stops << if gradient.color_stops.len == 1 { f32(index) } else { f32(stop.position) }
	}
	return stops
}

// A folded scope contributes its own alpha to the path. Only opacity
// inherited from an already open group requires an isolated raster.
fn chromium_svg_run_surface(commands []layout.PaintCommand, start int) ChromiumSVGSurface {
	wrapped := commands[start].kind == 'begin_css_effect_layer'
	if wrapped && commands[start + 1].kind == 'begin_css_effect_layer' {
		return .opacity_group
	}
	first := if wrapped { start + 1 } else { start }
	folded := if wrapped { commands[start].visual_layer().opacity } else { 1.0 }
	return if commands[first].group_opacity == folded {
		ChromiumSVGSurface.inline_path
	} else {
		ChromiumSVGSurface.opacity_group
	}
}

fn (mut app BrowserApp) draw_chromium_svg_fill_group(commands []layout.PaintCommand,
	layers []int, start int, page_x f32, page_y f32) int {
	$if macos {
		if !app.ctx.native_rendering || app.page_zoom != 1 || app.document == unsafe { nil }
			|| app.document.font_rendering_policy() != .chromium {
			return start
		}
		mut end := chromium_svg_nested_group_end(commands, layers, start)
		if end == start { end = chromium_svg_fill_run_end(commands, layers, start) }
		if end == start { return start }
		first := chromium_svg_first_path(commands, start, end)
		clips := chromium_svg_batch_clips(&commands[first]) or { return start }
		return app.draw_chromium_svg_run(commands, start, end, page_x, page_y, 1, clips,
			chromium_svg_run_surface(commands, start))
	}
	return start
}

fn chromium_svg_gradient_path(command &layout.PaintCommand, stroke bool, opacity f64,
	mut stop_storage [][]f32) ?C.VoxGraphitePath {
	data := command.svg_data
	mut kind := 1
	mut points := [6]f32{}
	mut gradient := painting.SVGGradientPaintStyle{}
	linear_style := if stroke { command.stroke_linear_gradient() } else { command.fill_linear_gradient() }
	radial_style := if stroke { command.stroke_radial_gradient() } else { command.fill_radial_gradient() }
	if linear := linear_style {
		gradient = linear.gradient
		points = [f32(linear.start_point.x), f32(linear.start_point.y),
			f32(linear.end_point.x), f32(linear.end_point.y), f32(0), f32(0)]!
	} else if radial := radial_style {
		kind = 2
		gradient = radial.gradient
		points = [f32(radial.start_center.x), f32(radial.start_center.y),
			f32(radial.start_radius), f32(radial.end_center.x), f32(radial.end_center.y),
			f32(radial.end_radius)]!
	}
	if gradient.color_stops.len == 0 { return none }
	stop_storage << chromium_svg_gradient_stops(gradient)
	stops := stop_storage.last()
	geometry := chromium_svg_path_geometry(command, stroke)
	alpha := if stroke { data.stroke_opacity } else { data.fill_opacity }
	local := gradient.gradient_transform or { painting.Affine{} }
	mut matrix := [f32(local.a), f32(local.c), f32(local.e), f32(local.b),
		f32(local.d), f32(local.f), f32(0), f32(0), f32(1)]!
	if geometry.non_scaling_stroke != 0 {
		// The stroke is drawn after the path matrix has been cancelled.
		// Its shader must follow the transformed centerline into layout space.
		m := geometry.matrix
		matrix = portable_svg_non_scaling_gradient_matrix([m[0], m[3], m[1], m[4], m[2], m[5]]!, matrix)
	}
	// SVG spread enumeration is pad/repeat/reflect; Skia is clamp/repeat/mirror.
	return C.VoxGraphitePath{
		...geometry
		gradient:           kind
		tile_mode:          int(gradient.spread_method)
		linear_color_space: int(gradient.color_space == .linear_srgb)
		stop_count:         stops.len / 5
		gradient_points:    points
		gradient_matrix:    matrix
		opacity:            f32(alpha * opacity)
		stops:              stops.data
	}
}
