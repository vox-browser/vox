module layout

import css
import math
import painting

// For two fully opaque gradient tiles, exclude is the symmetric difference
// of the clipped boxes. Represent that region with a single even-odd path.
fn css_opaque_exclusion_mask(node &Node, computed &css.ComputedProperties, border_rect painting.Rect,
	border_radii BoxRadii, used &UsedValues) ?painting.SVGMaskVisualData {
	value := computed.typed_property_value(.mask_image) or { return none }
	list := value.as_value_list() or { return none }
	if list.separator() != .comma || list.values().len != 2 { return none }
	if computed.mask_composite()[0] != .exclude { return none }
	clips := computed.mask_clip()
	if clips.len != 2 || !clips.contains(.content_box) || !clips.contains(.border_box) {
		return none
	}
	if computed.mask_mode().contains(.luminance) || !computed.corner_shape_parameters().all(it == 1) {
		return none
	}
	colors := color_resolution_context_for_typed_node(node, node.computed_values().color())
	for index, source in list.values() {
		if source !is css.LinearGradientStyleValue && source !is css.RadialGradientStyleValue { return none }
		size := css_mask_layer_value(computed, .mask_size, index) or { return none }
		if size is css.BackgroundSizeStyleValue {
			if size.size_x().to_keyword() != .auto || size.size_y().to_keyword() != .auto {
				return none
			}
		} else if size.to_keyword() != .auto { return none }
		repeat := css_mask_layer_value(computed, .mask_repeat, index) or { return none }
		if repeat !is css.RepeatStyleStyleValue { return none }
		if repeat.repeat_x() != .repeat || repeat.repeat_y() != .repeat { return none }
		gradient := resolve_background_gradient(source, border_rect.width, border_rect.height,
			computed.length_resolution_context(), colors) or { return none }
		if !gradient_stops_or_fallback(gradient).all(it.color.a == 255) { return none }
	}
	left := used.border_left.to_double() + used.padding_left.to_double()
	top := used.border_top.to_double() + used.padding_top.to_double()
	right := used.border_right.to_double() + used.padding_right.to_double()
	bottom := used.border_bottom.to_double() + used.padding_bottom.to_double()
	mut outer := border_rect
	mut inner := css_mask_inset_rect(border_rect, left, top, right, bottom)
	mut rounded_clip := inner
	if node.document().font_rendering_policy() == .chromium {
		scale := chromium_paint_pixel_scale(voidptr(node))
		outer = css_mask_snap_rect(outer, scale)
		inner = css_mask_snap_rect(inner, scale)
		rounded_clip = inner
		if border_radii != BoxRadii{} {
			// The rounded content clip also constrains the snapped image rect.
			// Blink rounds its negative outsets before applying them.
			rounded_clip = css_mask_inset_rect(outer, -math.floor(.5 - left * scale) / scale,
				-math.floor(.5 - top * scale) / scale, -math.floor(.5 - right * scale) / scale,
				-math.floor(.5 - bottom * scale) / scale)
			inner = inner.intersection(rounded_clip)
		}
	}
	bounds := compatibility_enclosing_int_rect(LayoutRect{outer.x, outer.y, outer.width, outer.height})
	mut segments := []painting.ClipPathSegment{cap: 20}
	append_rounded_mask_rect(mut segments, outer, outer, normalize_box_radii(border_radii, outer.width, outer.height))
	if inner.width > 0 && inner.height > 0 {
		inner_radii := css_mask_inset_radii(border_radii, outer, rounded_clip)
		append_rounded_mask_rect(mut segments, inner, rounded_clip, inner_radii)
	}
	operations := [painting.SVGMaskPaintOperation{
		kind: .path
		path: painting.ClipPathVisualData{
			bounding_rect: bounds
			segments: segments
			fill_rule: .even_odd
		}
		has_fill: true
		fill_color: painting.Color{255, 255, 255, 255}
	}]
	return painting.SVGMaskVisualData{
		bounding_rect: bounds
		mask_type: .alpha
		operations: operations
		cache_key: svg_mask_visual_cache_key(bounds, .alpha, operations)
		scope_id: svg_resource_scope_id(node, 3)
	}
}

fn css_mask_inset_rect(rect painting.Rect, left f64, top f64, right f64, bottom f64) painting.Rect {
	return painting.Rect{rect.x + left, rect.y + top, rect.width - left - right, rect.height - top - bottom}
}

fn css_mask_snap_rect(rect painting.Rect, scale f64) painting.Rect {
	snapped := pixel_snapped_layout_rect_at_scale(LayoutRect{rect.x, rect.y, rect.width, rect.height}, scale)
	return painting.Rect{snapped.x, snapped.y, snapped.width, snapped.height}
}

fn css_mask_inset_radii(radii BoxRadii, outer painting.Rect, inner painting.Rect) BoxRadii {
	left, top := inner.x - outer.x, inner.y - outer.y
	right, bottom := outer.right() - inner.right(), outer.bottom() - inner.bottom()
	return normalize_box_radii(BoxRadii{
		top_left: shrink_corner_radius(radii.top_left, left, top)
		top_right: shrink_corner_radius(radii.top_right, right, top)
		bottom_right: shrink_corner_radius(radii.bottom_right, right, bottom)
		bottom_left: shrink_corner_radius(radii.bottom_left, left, bottom)
	}, inner.width, inner.height)
}

// Intersect a corner ellipse with the snapped image edges. The arc keeps its
// original radii and its endpoints move to the intersections with those edges.
fn css_mask_corner_extent(radius CornerRadius, inset_x f64, inset_y f64) painting.Point {
	if radius.x <= inset_x || radius.y <= inset_y || radius.x == 0 || radius.y == 0 {
		return painting.Point{}
	}
	x := 1 - inset_x / radius.x
	y := 1 - inset_y / radius.y
	if x * x + y * y <= 1 { return painting.Point{} }
	return painting.Point{radius.x * (x - math.sqrt(1 - y * y)),
		radius.y * (y - math.sqrt(1 - x * x))}
}

fn append_rounded_mask_rect(mut segments []painting.ClipPathSegment, rect painting.Rect,
	clip painting.Rect, radii BoxRadii) {
	if rect.width <= 0 || rect.height <= 0 { return }
	left_inset := math.max(0, rect.x - clip.x)
	top_inset := math.max(0, rect.y - clip.y)
	right_inset := math.max(0, clip.right() - rect.right())
	bottom_inset := math.max(0, clip.bottom() - rect.bottom())
	tr := css_mask_corner_extent(radii.top_right, right_inset, top_inset)
	br := css_mask_corner_extent(radii.bottom_right, right_inset, bottom_inset)
	bl := css_mask_corner_extent(radii.bottom_left, left_inset, bottom_inset)
	tl := css_mask_corner_extent(radii.top_left, left_inset, top_inset)
	if rect != clip && (tr.x + tl.x > rect.width || br.x + bl.x > rect.width
		|| tr.y + br.y > rect.height || tl.y + bl.y > rect.height) {
		// A deeply clipped box can remove a complete edge. Retain the valid
		// inset contour for that case rather than emitting crossed segments.
		append_rounded_mask_rect(mut segments, rect, rect, css_mask_inset_radii(radii, clip, rect))
		return
	}
	corners := [radii.top_right, radii.bottom_right, radii.bottom_left, radii.top_left]!
	right, bottom := rect.right(), rect.bottom()
	starts := [painting.Point{right - tr.x, rect.y}, painting.Point{right, bottom - br.y},
		painting.Point{rect.x + bl.x, bottom}, painting.Point{rect.x, rect.y + tl.y}]!
	ends := [painting.Point{right, rect.y + tr.y}, painting.Point{right - br.x, bottom},
		painting.Point{rect.x, bottom - bl.y}, painting.Point{rect.x + tl.x, rect.y}]!
	segments << painting.ClipPathSegment{kind: .move_to, point: ends[3]}
	for index, radius in corners {
		segments << painting.ClipPathSegment{kind: .line_to, point: starts[index]}
		if starts[index] != ends[index] {
			segments << painting.ClipPathSegment{
				kind: .elliptical_arc_to
				point: ends[index]
				radii: painting.Size{radius.x, radius.y}
				sweep: true
			}
		}
	}
	segments << painting.ClipPathSegment{kind: .close_path}
}

// Generated mask images share the background gradient resolver. Keep them in
// the mask operation stream so even an opaque image establishes a mask group;
// dropping it changes how rounded descendants composite at the group's edge.
fn css_gradient_mask_operation(source css.StyleValue, rect painting.Rect,
	resolution css.LengthResolutionContext,
	colors css.ColorResolutionContext) ?painting.SVGMaskPaintOperation {
	if source !is css.LinearGradientStyleValue && source !is css.RadialGradientStyleValue {
		return none
	}
	if rect.width <= 0 || rect.height <= 0 { return none }
	gradient := resolve_background_gradient(source, rect.width, rect.height, resolution, colors) or {
		return none
	}
	mut stops := []painting.ColorStop{}
	for stop in css_gradient_svg_stops(gradient, gradient_stops_or_fallback(gradient)) {
		stops << painting.ColorStop{
			color:    painting.Color{stop.color.r, stop.color.g, stop.color.b, stop.color.a}
			position: stop.offset
		}
	}
	method := gradient.interpolation_method or {
		css.ColorInterpolationMethod(css.RectangularColorSpace.srgb)
	}
	color_space := if method is css.RectangularColorSpace && method == css.RectangularColorSpace.srgb_linear {
		painting.ColorInterpolationMethod.linear_srgb
	} else {
		painting.ColorInterpolationMethod.srgb
	}
	points := [painting.Point{rect.x, rect.y}, painting.Point{rect.right(), rect.y},
		painting.Point{rect.right(), rect.bottom()}, painting.Point{rect.x, rect.bottom()}]
	path := painting.ClipPathVisualData{
		segments: [
			painting.ClipPathSegment{ kind: .move_to, point: points[0] },
			painting.ClipPathSegment{ kind: .line_to, point: points[1] },
			painting.ClipPathSegment{ kind: .line_to, point: points[2] },
			painting.ClipPathSegment{ kind: .line_to, point: points[3] },
			painting.ClipPathSegment{ kind: .close_path },
		]
		polygon:  points
	}
	if gradient.kind == 'radial' {
		return painting.SVGMaskPaintOperation{
			kind:                 .path
			path:                 path
			has_fill:             true
			fill_radial_gradient: painting.SVGRadialGradientPaintStyle{
				gradient:   painting.SVGGradientPaintStyle{
					color_stops:        stops
					color_space:        color_space
					gradient_transform: painting.Affine{
						a: gradient.radius_x * rect.width
						d: gradient.radius_y * rect.height
						e: rect.x + gradient.center_x * rect.width
						f: rect.y + gradient.center_y * rect.height
					}
				}
				end_radius: 1
			}
		}
	}
	return painting.SVGMaskPaintOperation{
		kind:                 .path
		path:                 path
		has_fill:             true
		fill_linear_gradient: painting.SVGLinearGradientPaintStyle{
			gradient:    painting.SVGGradientPaintStyle{ color_stops: stops, color_space: color_space }
			start_point: painting.Point{rect.x + gradient.x1 * rect.width, rect.y + gradient.y1 * rect.height}
			end_point:   painting.Point{rect.x + gradient.x2 * rect.width, rect.y + gradient.y2 * rect.height}
		}
	}
}
