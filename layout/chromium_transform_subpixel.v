module layout

import css
import math
import painting

// PaintPropertyTreeBuilder::UpdateForPaintOffsetTranslation() rounds a
// transformed box's paint offset and keeps the fractional part only along
// axes that a scale-or-translation transform leaves unscaled; rotations
// discard it entirely. The box's content and its transform origin then both
// sit at the rounded offset. Returns the shift to that offset. Painted SVG
// roots already place their content there; GitHub's header carets are
// rotate(90deg) octicons at x=247.15625.
fn chromium_discarded_transform_subpixel_offset(matrix css.FloatMatrix4x4, x f64, y f64,
	scale f64) (f64, f64) {
	scale_or_translation := matrix.m12 == 0 && matrix.m21 == 0 && matrix.m13 == 0
		&& matrix.m23 == 0 && matrix.m31 == 0 && matrix.m32 == 0 && matrix.m41 == 0
		&& matrix.m42 == 0 && matrix.m43 == 0 && matrix.m44 == 1
	discard_x := !scale_or_translation || matrix.m11 != 1
	discard_y := !scale_or_translation || matrix.m22 != 1
	dx := if discard_x { math.round(x * scale) / scale - x } else { 0.0 }
	dy := if discard_y { math.round(y * scale) / scale - y } else { 0.0 }
	return dx, dy
}

// A translation preserves the paint offset's fractional part. An eligible
// hint that can change the axes resets it even at the identity transform.
fn chromium_transform_hint_resets_paint_origin(node &Node) bool {
	hint := node.computed_values().will_change()
	return (hint.has_property(.transform) || hint.has_property(.scale)
		|| hint.has_property(.rotate) || hint.has_property(.perspective)
		|| hint.has_property(.transform_style)) && node.is_transformable()
		&& chromium_will_change_transform_needs_surface(node)
}

// Non-replaced CSS boxes share a paint origin with their descendants. Replaced
// images and SVG roots establish their own local coordinate systems.
fn chromium_box_transform_axes(node &Node, matrix css.FloatMatrix4x4) (bool, bool) {
	if matrix.m13 != 0 || matrix.m23 != 0 || matrix.m31 != 0 || matrix.m32 != 0
		|| matrix.m33 != 1 || matrix.m34 != 0 || matrix.m41 != 0 || matrix.m42 != 0
		|| matrix.m43 != 0 || matrix.m44 != 1 || node.is_svg_box() || node.is_svg_svg_box()
		|| node.is_replaced_box() {
		return false, false
	}
	cross := matrix.m12 != 0 || matrix.m21 != 0
	return cross || matrix.m11 != 1, cross || matrix.m22 != 1
}

fn resolved_box_paint_transform(node &Node, computed &css.ComputedProperties, used &UsedValues,
	position css.CSSPixelPoint, state &LayoutState) css.FloatMatrix4x4 {
	ref := paintable_box_transform_reference_box(node, computed, used, position, state)
	matrix := resolved_computed_transform_4x4_matrix(computed, ref.x, ref.y, ref.width, ref.height)
	if node.document().font_rendering_policy() != .chromium { return matrix }
	snap_x, snap_y := chromium_box_transform_axes(node, matrix)
	if !snap_x && !snap_y && !node.is_svg_svg_box() { return matrix }
	border := paintable_box_border_reference_box(used, position)
	scale := chromium_paint_pixel_scale(voidptr(node))
	mut offset := painting.Point{}
	if node.is_svg_svg_box() {
		dx, dy := chromium_discarded_transform_subpixel_offset(matrix, border.x, border.y, scale)
		offset = painting.Point{dx, dy}
	} else {
		origin := ChromiumFragmentOrigin{border.x, border.y, snap_x, snap_y, scale}
		inherited := if parent := node.parent() {
			chromium_fragment_origin_adjustment(parent, state, true)
		} else { painting.Point{} }
		offset = origin.adjustment(inherited)
	}
	if offset.is_zero() { return matrix }
	return resolved_computed_transform_4x4_matrix(computed, ref.x + offset.x, ref.y + offset.y,
		ref.width, ref.height)
}
