module layout

import css
import math
import painting

fn is_svg_viewport_node(node &Node) bool {
	if node.is_svg_svg_box() { return true }
	if element := svg_element_for_layout_node(node) {
		return element.local_name() == 'symbol'
	}
	return false
}

// The outer SVG's CSS border edges and viewport clip start in the same
// paint space. Nested SVGs already receive this offset through their CTM.
fn svg_root_fragment_position(root &Node, state &LayoutState, position css.CSSPixelPoint) css.CSSPixelPoint {
	parent := root.parent() or { return position }
	mut session := state.paint_coordinates_
	mut adjustment := painting.Point{}
	if session != unsafe { nil } && session.svg_origin_parent == voidptr(parent) {
		adjustment = session.svg_origin_adjustment
	} else {
		adjustment = chromium_fragment_origin_adjustment(parent, state, true)
		if session != unsafe { nil } {
			session.svg_origin_parent = voidptr(parent)
			session.svg_origin_adjustment = adjustment
		}
	}
	if adjustment.is_zero() { return position }
	return css_pixel_point_add(position, css.CSSPixelPoint.from_values(adjustment.x, adjustment.y))
}

// SVGRootPainter::TransformToPixelSnappedBorderBox rounds the outer CSS
// border-box origin before entering SVG user space. Keep padding/borders and
// nested SVG transforms fractional, and leave committed layout unchanged.
fn svg_root_position_for_paint(root &Node, state &LayoutState, used &UsedValues) css.CSSPixelPoint {
	layout_position := paint_cumulative_offset(root, state, used)
	if root.document().font_rendering_policy() != .chromium { return layout_position }
	position := svg_root_fragment_position(root, state, layout_position)
	inset_x := used.padding_left.to_double() + used.border_left.to_double()
	inset_y := used.padding_top.to_double() + used.border_top.to_double()
	return css.CSSPixelPoint.from_values(
		math.floor(position.x().to_double() - inset_x + 0.5) + inset_x,
		math.floor(position.y().to_double() - inset_y + 0.5) + inset_y)
}
