module main

import layout
import math
import painting

// Image replay already clips to its snapped content box. Reapplying the
// same ancestor rectangle multiplies coverage on fractional translations.
fn chromium_coincident_image_clip(command &layout.PaintCommand, clip layout.PaintClip) bool {
	if command.kind !in ['draw_background_image', 'draw_replaced_image'] { return false }
	m := normalized_paint_transform(command.transform)
	if m[0] != 1 || m[1] != 0 || m[2] != 0 || m[3] != 1
		|| (m[4] == math.floor(m[4]) && m[5] == math.floor(m[5]))
		|| m != normalized_paint_transform(clip.transform) || !chromium_ordinary_rectangle_clip(clip) {
		return false
	}
	if command.kind == 'draw_background_image' {
		if command.image_data == unsafe { nil } { return false }
		// A fractional overflow clip may be tighter than the snapped paint box.
		r := clip.rect
		if r.x != math.floor(r.x) || r.y != math.floor(r.y)
			|| r.width != math.floor(r.width) || r.height != math.floor(r.height) { return false }
		data := command.image()
		return data.background_svg_document == none && data.background_static_svg_resource == none
			&& clip.rect == layout.LayoutRect{data.image_clip_x, data.image_clip_y,
				data.image_clip_width, data.image_clip_height}
	}
	paintable := command.image_paintable or { return false }
	if paintable.is_svg_image || paintable.border_radii.has_any_radius() { return false }
	converter := painting.new_device_pixel_converter(1) or { return false }
	rect := converter.rounded_device_rect(paintable.image_rect.translated(paintable.paint_offset_adjustment))
	return clip.rect == layout.LayoutRect{f64(rect.x), f64(rect.y), f64(rect.width), f64(rect.height)}
}
