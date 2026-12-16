module css

import os
import platform

const retain_eager_spacing_basis = os.getenv('VOX_RETAIN_EAGER_SPACING_BASIS') == '1'

// Computed normal spacing is already a zero length. Only resolve the font-size
// basis for values that still need conversion, such as animated percentages.
pub fn (c &ComputedProperties) text_spacing_length(property_id PropertyID) Length {
	value := c.property(property_id, .yes) or { return Length.make_px(0) }
	if !retain_eager_spacing_basis && value.css_value_handle != unsafe { nil } {
		box := unsafe { &TypedStyleValueBox(value.css_value_handle) }
		if box.value is LengthStyleValue { return box.value.length() }
	}
	return Length.from_style_value(value, Length.make_px(c.resolved_font_size_px()))
}

// Font-size metrics are already shared by the global size cache. Copy those
// values into each context and resolve its live line heights without retaining
// another metrics record on every computed style.
fn (c &ComputedProperties) length_font_metrics() (LengthFontMetrics, LengthFontMetrics) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	font_px := CSSPixels.nearest_value_for(c.resolved_font_size_px())
	mut font_metrics := computed_interpolation_font_metrics_for_size(font_px)
	font_metrics.line_height = c.line_height()
	mut root_font_metrics := computed_interpolation_font_metrics_for_size(CSSPixels.nearest_value_for(c.root_font_size_px_))
	root_font_metrics.line_height = CSSPixels.nearest_value_for(c.root_line_height_px_)
	return font_metrics, root_font_metrics
}

// Resolve a box-model length/percentage property (margin/padding/border-width/width/height/inset...) from
// THIS computed style to px, for the real layout engine (which holds a css.ComputedProperties, not a DOM
// element). `percentage_basis_px` is the reference for `%` (the containing block's inline size for
// horizontal box-model properties, block size for vertical). Returns none for `auto`, other keywords, and
// unsupported keywords. Viewport and root-font metrics are retained on the
// computed style so Layout resolves them against the same context StyleComputer
// used while computing the element.
pub fn (c &ComputedProperties) length_percentage_to_px(property_id PropertyID, percentage_basis_px f64) ?f64 {
	return computed_properties_length_percentage_to_px(c, property_id, percentage_basis_px)
}

fn (c &ComputedProperties) absolute_layout_length_to_px(length Length) CSSPixels {
	if !retain_absolute_length_context && length.unit_ == .px && length.value_ == 0 {
		c.report_exact_layout_length()
		return CSSPixels.from_raw(0)
	}
	if c.absolute_layout_lengths_are_truncated() {
		return CSSPixels.truncated_value_for(length.absolute_length_to_px_without_rounding())
	}
	return length.absolute_length_to_px()
}

fn computed_properties_length_percentage_to_px(c &ComputedProperties, property_id PropertyID, percentage_basis_px f64) ?f64 {
	value := c.property(property_id, .yes) or { return none }
	if !disable_borrowed_layout_scalars && value.css_value_handle != unsafe { nil } {
		box := unsafe { &TypedStyleValueBox(value.css_value_handle) }
		report_borrowed_layout_scalar()
		match box.value {
			LengthStyleValue {
				if box.value.length_.is_absolute() {
					return c.absolute_layout_length_to_px(box.value.length_).to_double()
				}
			}
			PercentageStyleValue {
				return LengthPercentage.from_percentage(box.value.percentage_).to_px(LengthResolutionContext{},
					CSSPixels.nearest_value_for(percentage_basis_px)).to_double()
			}
			NumberStyleValue {
				if property_id in [.stroke_width, .stroke_dashoffset] { return box.value.value_ }
				return none
			}
			CalculatedStyleValue {}
			FunctionStyleValue {
				if box.value.name_ != calc_size_function_name {
					return none
				}
			}
			else { return none }
		}
	}
	mut typed := style_value_logic_from_dom(property_id, value) or { return none }
	// A calc-size() with a calculation or any basis acts as that calculation;
	// one with a keyword basis has no length here, like the keyword.
	if style_value_is_calc_size(typed) {
		typed = StyleValue(calc_size_retained_equivalent(typed) or { return none })
	}
	// SVG accepts a unitless <number> for these presentation properties. In
	// user space that number is a CSS pixel, matching SVGLength::value() and
	// Ladybird's computed LengthPercentage representation.
	if typed.is_number() && property_id in [.stroke_width, .stroke_dashoffset] {
		return typed.as_number().number()
	}
	if !typed.is_length() && !typed.is_percentage() && !typed.is_calculated() {
		return none
	}
	// These conversions consume no font, viewport or query-container state.
	// Keep the same fixed-point conversion used by the layout-value accessor.
	if typed is LengthStyleValue {
		length := typed.length()
		if length.is_absolute() {
			return c.absolute_layout_length_to_px(length).to_double()
		}
	} else if typed is PercentageStyleValue {
		return LengthPercentage.from_style_value_logic(typed).to_px(LengthResolutionContext{},
			CSSPixels.nearest_value_for(percentage_basis_px)).to_double()
	}
	context := c.length_resolution_context()
	if typed is CalculatedStyleValue {
		length := typed.resolve_length(CalculationResolutionContext{
			percentage_basis:Length.make_css_px(CSSPixels.nearest_value_for(percentage_basis_px))
			length_resolution_context:context
		}) or { return none }
		return c.absolute_layout_length_to_px(length).to_double()
	}
	return LengthPercentage.from_style_value_logic(typed).to_px(context,
		CSSPixels.nearest_value_for(percentage_basis_px)).to_double()
}

// Return the retained computed StyleValue. ComputedProperties stores the same
// typed CSSStyleValue graph as C++; parsing css_text is only a compatibility
// boundary for hand-authored DOM values.
pub fn (c &ComputedProperties) typed_property_value(property_id PropertyID) ?StyleValue {
	value := c.property(property_id, .yes) or { return none }
	return style_value_logic_from_dom(property_id, value)
}

// Resolve a component of a typed composite value (for example a border-radius
// axis or a shadow offset) with this computed style's font/root/viewport
// metrics. This is Length::to_px(Length::ResolutionContext::for_layout_node())
// without a serialize/parse round trip.
pub fn (c &ComputedProperties) resolve_length_percentage_value_px(value StyleValue, percentage_basis_px f64) ?f64 {
	if !value.is_length() && !value.is_percentage() && !value.is_calculated() {
		return none
	}
	if value is LengthStyleValue {
		length := value.length()
		if length.is_absolute() {
			return c.absolute_layout_length_to_px(length).to_double()
		}
	} else if value is PercentageStyleValue {
		return LengthPercentage.from_style_value_logic(value).to_px(LengthResolutionContext{},
			CSSPixels.nearest_value_for(percentage_basis_px)).to_double()
	}
	context := c.length_resolution_context()
	return LengthPercentage.from_style_value_logic(value).to_px(context,
		CSSPixels.nearest_value_for(percentage_basis_px)).to_double()
}

// Length::ResolutionContext::for_layout_node(), using the metrics retained by
// ComputedProperties during StyleComputer::compute_property_values().
pub fn (c &ComputedProperties) length_resolution_context() LengthResolutionContext {
	font_metrics, root_font_metrics := c.length_font_metrics()
	mut context := LengthResolutionContext{
		viewport_rect:                                c.viewport_rect_
		font_metrics:                                 font_metrics
		root_font_metrics:                            root_font_metrics
		font_metrics_depend_on_viewport_metrics:      c.font_metrics_depend_on_viewport_metrics()
		root_font_metrics_depend_on_viewport_metrics: c.root_font_metrics_depend_on_viewport_metrics_
	}
	context.use_chromium_geometry = c.length_context_uses_chromium_geometry()
	if subject := c.subject_element_ {
		context.subject_element = subject
		context.subject_is_pseudo = c.subject_is_pseudo_
		context.subject_inline_axis_is_horizontal = c.writing_mode() == .horizontal_tb
		context.query_container_cache = &LengthQueryContainerCache{}
	}
	return context
}

// The use_chromium_geometry of length_resolution_context().
fn (c &ComputedProperties) length_context_uses_chromium_geometry() bool {
	if subject := c.subject_element_ {
		return subject.document().font_rendering_policy() == .chromium
	}
	if c.cached_first_available_computed_font_ != unsafe { nil } {
		return c.cached_first_available_computed_font_.font_rendering_policy == .chromium
	}
	return false
}

// This computed style's font-size in px (already absolute in a computed style). Falls back to 16px.
pub fn (c &ComputedProperties) resolved_font_size_px() f64 {
	value := c.property(.font_size, .yes) or { return 16.0 }
	if !disable_borrowed_layout_scalars && value.css_value_handle != unsafe { nil } {
		box := unsafe { &TypedStyleValueBox(value.css_value_handle) }
		if box.value is LengthStyleValue && box.value.length_.is_absolute() {
			return box.value.length_.absolute_length_to_px_without_rounding()
		}
		return 16.0
	}
	typed := style_value_logic_from_dom(.font_size, value) or { return 16.0 }
	if typed.is_length() {
		length := typed.as_length().length()
		if length.is_absolute() {
			return length.absolute_length_to_px_without_rounding()
		}
	}
	return 16.0
}

@[inline]
fn (c &ComputedProperties) absolute_layout_lengths_are_truncated() bool {
	if subject := c.subject_element_ {
		return subject.document().font_rendering_policy() == .chromium
	}
	return c.cached_first_available_computed_font_ != unsafe { nil }
		&& c.cached_first_available_computed_font_.font_rendering_policy == .chromium
}
