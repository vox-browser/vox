module layout

import math
import painting

// Blink resets subpixel accumulation at a paint containment boundary or a
// hint that may change the axes of a transform. A translation alone keeps
// the inherited fraction. Round the border origin in the enclosing paint
// space, leaving descendant advances and padding at their layout precision.
fn chromium_text_paint_offset(box &BlockBox, inherited painting.Point) painting.Point {
	if !box.snaps_background_rect || box.layout_handle == unsafe { nil } {
		return inherited
	}
	node := unsafe { &Node(box.layout_handle) }
	if !node.has_style() || (!node.has_paint_containment()
		&& !chromium_transform_hint_resets_paint_origin(node)) {
		return inherited
	}
	rect := box.border_box()
	scale := chromium_paint_pixel_scale(box.layout_handle)
	return painting.Point{
		x: math.floor((rect.x + inherited.x) * scale + 0.5) / scale - rect.x
		y: math.floor((rect.y + inherited.y) * scale + 0.5) / scale - rect.y
	}
}
