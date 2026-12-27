module layout

import painting

// Blink resets subpixel accumulation at a paint containment boundary or on
// axes reset by a transform or its hint. A translation alone keeps
// the inherited fraction. Round the border origin in the enclosing paint
// space, leaving descendant advances and padding at their layout precision.
fn chromium_text_paint_offset(box &BlockBox, inherited painting.Point) painting.Point {
	if !box.snaps_background_rect || box.layout_handle == unsafe { nil } {
		return inherited
	}
	node := unsafe { &Node(box.layout_handle) }
	if !node.has_style() { return inherited }
	reset := node.has_paint_containment() || chromium_transform_hint_resets_paint_origin(node)
	mut snap_x := reset
	mut snap_y := reset
	if !reset {
		if !box.uses_own_paint_transform_4x4 { return inherited }
		snap_x, snap_y = chromium_box_transform_axes(node, box.own_paint_transform_4x4)
		if !snap_x && !snap_y { return inherited }
	}
	rect := box.border_box()
	origin := ChromiumFragmentOrigin{rect.x, rect.y, snap_x, snap_y,
		chromium_paint_pixel_scale(box.layout_handle)}
	return origin.adjustment(inherited)
}
