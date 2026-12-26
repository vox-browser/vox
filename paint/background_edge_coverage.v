module main

import layout
import math
import painting

// A bitmap covering an integral CSS box must follow its backing fill through
// a fractional translation, even when the containing picture is shared.
fn chromium_translated_background_box(command &layout.PaintCommand) bool {
	if command.kind != 'draw_background_image' || command.image_data == unsafe { nil } {
		return false
	}
	m := normalized_paint_transform(command.transform)
	if !chromium_fractional_translation(m) { return false }
	data := command.image_data
	return data.background_svg_document == none && data.background_static_svg_resource == none
		&& data.background_paint_rect_snap == 0 && data.image_clip_radii == layout.BoxRadii{}
		&& command.x == data.image_clip_x && command.y == data.image_clip_y
		&& command.width == data.image_clip_width && command.height == data.image_clip_height
		&& command.x == math.floor(command.x) && command.y == math.floor(command.y)
		&& command.width == math.floor(command.width) && command.height == math.floor(command.height)
}

fn chromium_fractional_translation(m [6]f64) bool {
	return m[0] == 1 && m[1] == 0 && m[2] == 0 && m[3] == 1
		&& (m[4] != math.floor(m[4]) || m[5] != math.floor(m[5]))
}

// A containing rounded clip already limits these edges. Let it supply their
// antialiasing, preserving any tighter edges of the inner overflow rectangle.
fn chromium_inner_clip_rect(inner painting.Rect, outer painting.Rect, m [6]f64) painting.Rect {
	if inner.width <= 0 || inner.height <= 0 || inner.x < outer.x || inner.y < outer.y || inner.right() > outer.right()
		|| inner.bottom() > outer.bottom() {
		return inner
	}
	device := chromium_image_device_clip(inner, inner, m, true, false)
	left := if inner.x == outer.x { device.x } else { inner.x }
	top := if inner.y == outer.y { device.y } else { inner.y }
	right := if inner.right() == outer.right() { device.right() } else { inner.right() }
	bottom := if inner.bottom() == outer.bottom() { device.bottom() } else { inner.bottom() }
	return painting.Rect{left, top, right - left, bottom - top}
}

fn chromium_background_edge_clip(command &layout.PaintCommand, clip layout.PaintClip, index int) layout.PaintClip {
	if clip.is_svg_mask || clip.is_svg_content_mask { return clip }
	m := normalized_paint_transform(clip.transform)
	if !chromium_fractional_translation(m) { return clip }
	r := clip.rect
	rect := painting.Rect{r.x, r.y, r.width, r.height}
	if !clip.is_path && clip.corner_radii == layout.BoxRadii{} {
		if command.clip_list == unsafe { nil } || index <= 0 { return clip }
		for prior in command.clip_list.items[..index] {
			if prior.is_path || prior.is_svg_mask || prior.is_svg_content_mask
				|| prior.corner_radii == layout.BoxRadii{} || normalized_paint_transform(prior.transform) != m {
				continue
			}
			a := prior.rect
			expanded := chromium_inner_clip_rect(rect, painting.Rect{a.x, a.y, a.width, a.height}, m)
			if expanded != rect {
				return layout.PaintClip{ ...clip, rect: layout.LayoutRect{expanded.x, expanded.y, expanded.width, expanded.height} }
			}
		}
		return clip
	}
	if m != normalized_paint_transform(command.transform) { return clip }
	if command.kind == 'fill_rect' {
		if !command.antialiased_rect || command.radius != 0 { return clip }
	} else if !chromium_translated_background_box(command) {
		return clip
	}
	box := painting.Rect{command.x, command.y, command.width, command.height}
	contour := if clip.is_path { box } else { rect }
	expanded := chromium_inner_clip_rect(box, contour, m)
	if expanded == box { return clip }
	path := if clip.is_path {
		clip.path_data
	} else {
		layout.compatibility_rounded_clip_path(rect, clip.corner_radii)
	}
	adjusted := chromium_background_edge_path(path, contour, box, expanded) or { return clip }
	return layout.PaintClip{ ...clip, is_path: true, path_data: adjusted }
}

// Extend only coincident straight edges to pixel boundaries. Keep the
// original arcs and their endpoints intact, including on shared paths.
fn chromium_background_edge_path(path []f32, contour painting.Rect, box painting.Rect, expanded painting.Rect) ?[]f32 {
	stride := layout.compatibility_clip_path_segment_stride
	if path.len != 10 * stride || path[0] != 0 || path[9 * stride] != 5 { return none }
	edges := [contour.y, contour.right(), contour.bottom(), contour.x]!
	// Recognize the clockwise SVG rect contour only. In particular a
	// fractional inset, even on just one side, remains an authored crop.
	for i in 0 .. 4 {
		line := (2 * i + 1) * stride
		arc := line + stride
		axis := 2 - i % 2
		from := path[line - stride + 3 - axis]
		to := path[line + 3 - axis]
		low := if i % 2 == 0 { contour.x } else { contour.y }
		high := if i % 2 == 0 { contour.right() } else { contour.bottom() }
		if (i < 2 && from > to) || (i >= 2 && from < to)
			|| math.min(from, to) < low || math.max(from, to) > high
			|| path[arc + 7] <= 0 || path[arc + 8] <= 0
			|| path[line] != 1 || path[arc] != 4 || path[arc + 9] != 0
			|| path[arc + 10] != 0 || path[arc + 11] != 1
			|| path[line + axis] != edges[i] || path[line - stride + axis] != edges[i] {
			return none
		}
	}
	if path[8 * stride + 1] != path[1] || path[8 * stride + 2] != path[2] { return none }
	original := [box.y, box.right(), box.bottom(), box.x]!
	limits := [expanded.y, expanded.right(), expanded.bottom(), expanded.x]!
	mut adjusted := []f32{cap: 18 * stride}
	adjusted << path[..stride]
	for i in 0 .. 4 {
		line := (2 * i + 1) * stride
		if edges[i] == original[i] && limits[i] != original[i] {
			for point in [line - stride, line] {
				start := adjusted.len
				adjusted << path[point..point + stride]
				adjusted[start] = 1
				adjusted[start + 2 - i % 2] = f32(limits[i])
			}
		}
		adjusted << path[line..line + 2 * stride]
	}
	adjusted << path[9 * stride..]
	return adjusted
}
