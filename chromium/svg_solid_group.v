module main

import cpuraster
import layout
import painting
import math

// Keep coverage between adjacent solid SVG paths, including translucent
// strokes such as the native textarea grip, until their shared MSAA resolve.
// The surrounding command stream retains ownership of masks and effects.
fn chromium_svg_solid_path_supported(command &layout.PaintCommand) bool {
	return chromium_svg_solid_path_supported_with_clips(command, false)
}

// Whole compositor recordings retain each native rounded clip. Scalar SVG
// batches carry only their intersected rectangular viewport.
fn chromium_svg_compositor_path_supported(command &layout.PaintCommand) bool {
	// Whole pictures retain Skia's complete stroked-path bounds, including
	// curves, round caps and joins. Gap checks still need line-only bounds.
	return chromium_shared_recording_clips_supported(command)
		&& chromium_svg_simple_path_supported(command, true, true)
}

fn chromium_svg_solid_path_supported_with_clips(command &layout.PaintCommand,
	rounded_clips bool) bool {
	return chromium_svg_simple_path_supported(command, rounded_clips, false)
}

// A complete picture uses Skia's stroked-path bounds. It can retain round
// caps, curves and joins without the simple-path restrictions of gap checks.
fn chromium_svg_picture_path_supported(command &layout.PaintCommand) bool {
	return chromium_svg_simple_path_supported(command, false, true)
}

fn chromium_svg_simple_path_supported(command &layout.PaintCommand,
	rounded_clips bool, allow_curved_strokes bool) bool {
	has_fill := command.color != ''
	has_stroke := command.stroke_color != '' && command.stroke_width > 0
	if command.kind != 'draw_svg_path' || command.opacity != 1 || command.group_opacity != 1
		|| has_fill == has_stroke || command.svg_data == unsafe { nil }
		|| command.clip_outs.len != 0 || command.recording_clip != none {
		return false
	}
	data := command.svg_data
	if data.path_data.len < layout.compatibility_clip_path_segment_stride
		|| data.stroke_dasharray.len != 0 || data.fill_pattern != none
		|| data.stroke_pattern != none || data.svg_gradient_data != none {
		return false
	}
	if has_stroke && data.non_scaling_stroke { return false }
	if has_stroke && !allow_curved_strokes {
		// This predicate also protects callers using the narrower MSAA
		// trigger bounds, which enclose only butt-ended line segments.
		if data.stroke_linecap != 0 { return false }
		mut at_start := false
		stride := layout.compatibility_clip_path_segment_stride
		for offset := 0; offset + stride <= data.path_data.len; offset += stride {
			kind := int(data.path_data[offset])
			if kind == 0 {
				at_start = true
			} else if kind == 1 && at_start {
				at_start = false
			} else {
				return false
			}
		}
	}
	if command.has_clip && command.clip_list != unsafe { nil } {
		for clip in command.clip_list.items {
			matrix := normalized_paint_transform(clip.transform)
			if clip.is_path || clip.is_svg_mask || clip.is_svg_content_mask
				|| matrix[1] != 0 || matrix[2] != 0 {
				return false
			}
			if !rounded_clips && clip.corner_radii != layout.BoxRadii{} {
				// A rounded ancestor cannot affect this path when its full
				// conservative AA/stroke enclosure lies inside the clip.
				bounds := chromium_msaa_trigger_rect(command) or { return false }
				if !chromium_opaque_clip_contains(clip, bounds) { return false }
			}
		}
	}
	return true
}

fn chromium_svg_solid_run_end(commands []layout.PaintCommand, layers []int, start int) int {
	if start < 0 || start >= commands.len || (layers.len != 0 && layers.len != commands.len)
		|| !chromium_svg_solid_path_supported(&commands[start]) {
		return start
	}
	first := &commands[start]
	mut end := start + 1
	for end < commands.len && end - start < 32768 {
		next := &commands[end]
		// Axis-aligned rectangular clips are fully represented by the scalar
		// intersection, even when nested viewport mapping copied their lists.
		if (layers.len != 0 && layers[end] != layers[start])
			|| !chromium_svg_solid_path_supported(next) || next.has_clip != first.has_clip
			|| next.clip_x != first.clip_x || next.clip_y != first.clip_y
			|| next.clip_width != first.clip_width || next.clip_height != first.clip_height {
			break
		}
		end++
	}
	// The leaf SVG bridge rounds paint opacity into its byte alpha. Use the
	// recording's float alpha for a single translucent paint as well.
	alpha := if first.color == '' {
		first.svg_data.stroke_opacity
	} else {
		first.svg_data.fill_opacity
	}
	return if end - start >= 2 || alpha != 1
		|| first.retained_svg_solid_alpha(first.color == '') != none {
		end
	} else {
		start
	}
}

fn chromium_svg_solid_paint_alpha(command &layout.PaintCommand, stroke bool, byte_alpha u8) f64 {
	return command.retained_svg_solid_alpha(stroke) or { f64(byte_alpha) / 255 }
}

fn (mut app BrowserApp) draw_chromium_svg_solid_group(commands []layout.PaintCommand,
	layers []int, start int, page_x f32, page_y f32) int {
	end := chromium_svg_solid_run_end(commands, layers, start)
	return app.draw_chromium_svg_run(commands, start, end, page_x, page_y, 1, [][12]f32{}, .inline_path)
}

// One paint can carry the scope's opacity without quantizing an intermediate image.
fn chromium_svg_folded_opacity(commands []layout.PaintCommand, layers []int, start int) ?f64 {
	end := chromium_svg_opacity_group_end(commands, start)
	if end == start || (layers.len != 0 && (layers.len != commands.len
		|| layers[start] != layers[start + 1] || layers[start] != layers[start + 2])) {
		return none
	}
	inner := &commands[start + 1]
	opening := &commands[start]
	// A CSS SVG viewport resolves its translucent paint into a bitmap before
	// applying CSS opacity. Inner SVG graphics can fold a single paint instead.
	if !opening.visual_layer().svg_graphics_opacity
		&& inner.retained_svg_solid_alpha(inner.color == '') != none {
		return none
	}
	if f32(inner.opacity) != f32(inner.group_opacity) {
		return none
	}
	matrix := multiply_paint_transforms(inner.transform, inner.svg_data.path_transform)
	if matrix[0] != 1 || matrix[1] != 0 || matrix[2] != 0 || matrix[3] != 1 {
		return none
	}
	if !chromium_svg_opacity_clip_contains_fill(opening, inner) { return none }
	return opening.visual_layer().opacity
}

fn chromium_svg_opacity_clip_contains_fill(opening &layout.PaintCommand, inner &layout.PaintCommand) bool {
	if opening.clip_outs.len != 0 || opening.recording_clip != none { return false }
	outer := chromium_svg_batch_clips(opening) or { return false }
	if outer.len > 0 {
		clip := chromium_svg_batch_clips(inner) or { return false }
		if outer != clip { return false }
	}
	// Preserve the opening scope's ancestor bounds as well as the path clip.
	if clip := opening.effect_ancestor_clip() {
		if !inner.has_clip || clip.x > inner.clip_x || clip.y > inner.clip_y
			|| clip.x + clip.width < inner.clip_x + inner.clip_width
			|| clip.y + clip.height < inner.clip_y + inner.clip_height {
			return false
		}
	}
	return true
}

fn (mut app BrowserApp) draw_chromium_svg_opacity_group(commands []layout.PaintCommand,
	layers []int, start int, page_x f32, page_y f32) int {
	end := app.draw_chromium_svg_fill_group(commands, layers, start, page_x, page_y)
	if end > start { return end }
	opacity := chromium_svg_folded_opacity(commands, layers, start) or { return start }
	drawn := app.draw_chromium_svg_run(commands, start + 1, start + 2,
		page_x, page_y, opacity, [][12]f32{}, .inline_path)
	return if drawn == start + 2 { start + 3 } else { start }
}

// A stroke can reach outside the MSAA trigger bounds at a square cap or
// miter join. Enclose the decoded centerline (including corrected arc radii)
// and expand in the space in which the stroke is drawn.
fn chromium_svg_batch_bounds(command &layout.PaintCommand, scale f64) ?layout.LayoutRect {
	data := command.svg_data
	if data == unsafe { nil } { return none }
	if command.stroke_color == '' && !data.has_gradient_stroke() {
		return chromium_msaa_trigger_rect(command)
	}
	width := f32(command.stroke_width * if data.non_scaling_stroke { scale } else { 1.0 })
	miter := f32(data.stroke_miterlimit)
	if !(width > 0) || !math.is_finite(f64(width)) || !math.is_finite(f64(miter)) {
		return none
	}
	local := cpuraster.canvas_path(data.path_data, false).bounds() or { return none }
	m := multiply_paint_transforms(command.transform, data.path_transform)
	bounds := portable_svg_stroke_enclosure(data, local,
		painting.Affine{m[0], m[1], m[2], m[3], m[4], m[5]}, width, miter)
	return layout.LayoutRect{bounds.x, bounds.y, bounds.width, bounds.height}
}

fn chromium_svg_run_viewport(commands []layout.PaintCommand, start int,
	end int, scale f64) ?layout.LayoutRect {
	if start < 0 || end <= start || end > commands.len { return none }
	mut left := math.inf(1)
	mut top := math.inf(1)
	mut right := math.inf(-1)
	mut bottom := math.inf(-1)
	for index in start .. end {
		if commands[index].kind in ['begin_css_effect_layer', 'end_css_effect_layer'] { continue }
		bounds := chromium_svg_batch_bounds(&commands[index], scale) or { return none }
		left = math.min(left, bounds.x)
		top = math.min(top, bounds.y)
		right = math.max(right, bounds.x + bounds.width)
		bottom = math.max(bottom, bounds.y + bounds.height)
	}
	// The native batch uses a non-antialiased viewport clip. Enclose its
	// safety bounds in whole pixels so a downscaled SVG keeps edge samples.
	left = math.floor(left)
	top = math.floor(top)
	right = math.ceil(right)
	bottom = math.ceil(bottom)
	first_index := chromium_svg_first_path(commands, start, end)
	if first_index >= end { return none }
	first := &commands[first_index]
	if first.has_clip {
		left = math.max(left, first.clip_x)
		top = math.max(top, first.clip_y)
		right = math.min(right, first.clip_x + first.clip_width)
		bottom = math.min(bottom, first.clip_y + first.clip_height)
	}
	if right <= left || bottom <= top { return layout.LayoutRect{} }
	return layout.LayoutRect{left, top, right - left, bottom - top}
}

fn chromium_svg_path_geometry(command &layout.PaintCommand, stroke bool) C.VoxGraphitePath {
	data := command.svg_data
	matrix := multiply_paint_transforms(command.transform, data.path_transform)
	return C.VoxGraphitePath{
		matrix:             [f32(matrix[0]), f32(matrix[2]), f32(matrix[4]), f32(matrix[1]),
			f32(matrix[3]), f32(matrix[5]), f32(0), f32(0), f32(1)]!
		segments:           data.path_data.data
		segment_count:      data.path_data.len / layout.compatibility_clip_path_segment_stride
		even_odd:           int(data.fill_even_odd)
		stroke:             int(stroke)
		non_scaling_stroke: int(stroke && data.non_scaling_stroke)
		dash_count:         if stroke { data.stroke_dasharray.len } else { 0 }
		dash_intervals:     if stroke { data.stroke_dasharray.data } else { unsafe { nil } }
		dash_offset:        if stroke { data.stroke_dashoffset } else { 0.0 }
		line_cap:           data.stroke_linecap
		line_join:          data.stroke_linejoin
		stroke_width:       f32(command.stroke_width)
		miter_limit:        f32(data.stroke_miterlimit)
	}
}

fn (mut colors PaintColorCache) chromium_svg_solid_path(command &layout.PaintCommand,
	stroke bool, paint_opacity f64) C.VoxGraphitePath {
	data := command.svg_data
	geometry := chromium_svg_path_geometry(command, stroke)
	color := if stroke {
		colors.color_with_retained(command.stroke_color, 1,
			command.retained_svg_stroke_color())
	} else {
		colors.color_with_retained(command.color, 1,
			command.retained_svg_fill_color())
	}
	precise := command.retained_svg_solid_components(stroke)
	components := precise or {
		[f64(color.r) / 255, f64(color.g) / 255, f64(color.b) / 255, f64(color.a) / 255]!
	}
	return C.VoxGraphitePath{
		...geometry
		red:                color.r
		green:              color.g
		blue:               color.b
		alpha:              color.a
		has_float_alpha:    1
		has_float_color:    int(precise != none)
		float_color:        [f32(components[0]), f32(components[1]), f32(components[2]),
			f32(components[3])]!
		opacity:            f32(chromium_svg_solid_paint_alpha(command, stroke, color.a) * if stroke {
			data.stroke_opacity
		} else {
			data.fill_opacity
		} * paint_opacity)
	}
}

// Keep both paints in the same batch and leave the retained command intact.
// Only the stroke carries dash intervals, even when it precedes the fill.
fn (mut colors PaintColorCache) append_chromium_svg_paints(command &layout.PaintCommand,
	opacity f64, mut paths []C.VoxGraphitePath, mut stop_storage [][]f32) bool {
	data := command.svg_data
	order := [data.stroke_first, !data.stroke_first]!
	for stroke in order {
		if stroke && !(command.stroke_width > 0) { continue }
		gradient := if stroke { data.has_gradient_stroke() } else { data.has_gradient_fill() }
		if gradient {
			paint := chromium_svg_gradient_path(command, stroke, opacity, mut stop_storage) or { return false }
			paths << paint
		} else if (stroke && command.stroke_color != '') || (!stroke && command.color != '') {
			paths << colors.chromium_svg_solid_path(command, stroke, opacity)
		}
	}
	return true
}

// Non-scaling strokes keep CSS lengths when the viewBox changes. Only
// the document's layout scale should affect their width and dash pattern.
fn chromium_svg_layout_stroke(command &layout.PaintCommand, scale f64) layout.PaintCommand {
	data := command.svg_data
	return layout.PaintCommand{
		...*command
		stroke_width: command.stroke_width * scale
		svg_data: &layout.PaintSVGPathData{
			...*data
			stroke_dasharray: data.stroke_dasharray.map(it * scale)
			stroke_dashoffset: data.stroke_dashoffset * scale
		}
	}
}

fn (mut colors PaintColorCache) append_chromium_svg_scaled_paints(command &layout.PaintCommand,
	opacity f64, scale f64, mut paths []C.VoxGraphitePath, mut stop_storage [][]f32,
	mut dash_storage [][]f64) bool {
	if scale != 1 && command.svg_data.non_scaling_stroke {
		scaled := chromium_svg_layout_stroke(command, scale)
		if scaled.svg_data.stroke_dasharray.len > 0 {
			dash_storage << scaled.svg_data.stroke_dasharray
		}
		return colors.append_chromium_svg_paints(&scaled, opacity, mut paths, mut stop_storage)
	}
	return colors.append_chromium_svg_paints(command, opacity, mut paths, mut stop_storage)
}

fn (mut app BrowserApp) draw_chromium_svg_run(commands []layout.PaintCommand,
	start int, end int, page_x f32, page_y f32, opacity f64, clips [][12]f32, surface ChromiumSVGSurface) int {
	$if macos {
		if !app.ctx.native_rendering || app.page_zoom != 1 || app.document == unsafe { nil }
			|| app.document.font_rendering_policy() != .chromium {
			return start
		}
		if end == start { return start }
		scale := app.document.layout_coordinate_scale()
		viewport := chromium_svg_run_viewport(commands, start, end, scale) or { return start }
		if viewport.width <= 0 || viewport.height <= 0 { return end }
		mut paths := []C.VoxGraphitePath{cap: end - start}
		// Keep descriptor buffers alive until the native batch returns.
		mut stop_storage := [][]f32{}
		mut dash_storage := [][]f64{}
		mut children := []ChromiumSVGScope{}
		mut paint_opacity := opacity
		mut folded := false
		for index in start .. end {
			command := &commands[index]
			if command.kind == 'begin_css_effect_layer' {
				scope := command.visual_layer_data or { return start }
				folded = !chromium_svg_needs_child_layer(commands, index)
				if folded {
					paint_opacity = scope.opacity
				} else {
					children << ChromiumSVGScope{paths.len, scope.opacity}
					// Two layers can start on the same paint. Reserve a separate
					// descriptor for the outer one so neither opacity is lost.
					if commands[index + 1].kind == 'begin_css_effect_layer' {
						paths << C.VoxGraphitePath{}
					}
				}
				continue
			}
			if command.kind == 'end_css_effect_layer' {
				if folded {
					folded = false
					paint_opacity = opacity
				} else {
					if children.len == 0 { return start }
					child := children.pop()
					if paths.len == child.opening { return start }
					paths[child.opening] = C.VoxGraphitePath{
						...paths[child.opening]
						layer_count:   paths.len - child.opening
						layer_opacity: f32(child.opacity)
					}
				}
				continue
			}
			if !app.paint_colors.append_chromium_svg_scaled_paints(command, paint_opacity, scale,
				mut paths, mut stop_storage, mut dash_storage) { return start }
		}
		app.flush_rounded_rect_underlay(page_x, page_y, int(app.ctx.height))
		identity := [f32(1), 0, 0, 1, 0, 0]!
		rounded := if clips.len > 0 { clips.data } else { unsafe { nil } }
		if C.native_draw_svg_path_batch(paths.data, paths.len, &identity[0], f32(viewport.x),
			f32(viewport.y), f32(viewport.width), f32(viewport.height), page_x, page_y, 0,
			f32(app.ctx.width), f32(app.ctx.height), rounded, clips.len, int(surface)) != 0 {
			return end
		}
	}
	return start
}

fn (mut app BrowserApp) draw_nested_svg_commands(commands []layout.PaintCommand,
	transform [6]f64, origin painting.IntPoint, opacity f64, page_x f32, page_y f32,
	window_height int) {
	mapped := commands.map(layout.paint_command_for_nested_viewport(it, transform, origin, opacity))
	mut end := 0
	for index, command in mapped {
		if index < end { continue }
		end = app.draw_chromium_svg_rectangular_mask(mapped, [], index, page_x, page_y)
		if end > index { continue }
		end = app.draw_chromium_svg_opacity_group(mapped, [], index, page_x, page_y)
		if end > index { continue }
		end = app.draw_chromium_svg_solid_group(mapped, [], index, page_x, page_y)
		if end > index { continue }
		app.draw_command(command, page_x, page_y, window_height)
	}
}

// Leaf replay uses the same retained solid paint as batched SVG recordings.
fn chromium_svg_precise_paint(command &layout.PaintCommand, stroke bool, opacity f64) ?[4]f32 {
	components := command.retained_svg_solid_components(stroke) or { return none }
	return [f32(components[0]), f32(components[1]), f32(components[2]), f32(components[3] * opacity)]!
}
