module layout

import css
import math

// SVG strokes use float user-space lengths in Chromium. A box-layout
// LayoutUnit truncates 1.2px to 1.1875px and changes multisample coverage.
fn svg_used_stroke_width(values &css.ComputedValues, percentage_basis f64, chromium bool) f64 {
	if !chromium {
		return values.length_percentage_to_px(.stroke_width, percentage_basis) or { 1.0 }
	}
	return chromium_svg_stroke_length(values.stroke_width(), values.length_resolution_context(),
		percentage_basis)
}

// Dash lengths and offsets use the same unrounded user units as stroke width.
fn chromium_svg_stroke_length(value css.LengthPercentage, context css.LengthResolutionContext,
	percentage_basis f64) f64 {
	if value.is_percentage() {
		return f64(f32(percentage_basis * value.percentage().as_fraction()))
	}
	length := if value.is_length() {
		value.length()
	} else {
		css.Length.resolve_calculated_with_px(value.calculated(), context,
			css.CSSPixels.nearest_value_for(percentage_basis))
	}
	return f64(f32(length.to_px_without_rounding(context)))
}

// SVG stroke percentages refer to the normalized viewport diagonal.
fn svg_normalized_diagonal(width f64, height f64) f64 {
	return math.sqrt((width * width + height * height) * 0.5)
}
