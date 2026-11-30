// Copyright (c) 2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

module layout

import dom
import math
import painting
import svg

// A viewport's own border box and viewBox transform are not its SVG object
// bounds. Union its rendered children's geometry in the viewport's user space,
// retaining child transforms and the placement of nested SVG viewports.
pub fn svg_dom_viewport_bounds(element &dom.Element) dom.DOMRect {
	mut document := element.document()
	document.update_layout_if_needed_for_node(element.as_node(), .svg_graphics_element_get_bbox)
	dom_layout := element.as_node().unsafe_layout_node() or { return dom.DOMRect{} }
	handle := dom_layout.real_layout_handle()
	if handle == unsafe { nil } { return dom.DOMRect{} }
	node := unsafe { &Node(handle) }
	if !node.is_svg_svg_box() { return dom.DOMRect{} }
	result := document_layout_result(document) or { return dom.DOMRect{} }
	bounds := svg_dom_object_bounds(node, result.state) or { return dom.DOMRect{} }
	return dom.DOMRect{ x: bounds.x, y: bounds.y, width: bounds.width, height: bounds.height }
}

fn svg_dom_object_bounds(node &Node, state &LayoutState) ?painting.Rect {
	styled := node.as_node_with_style() or { return none }
	used := state.try_get(styled) or { return none }
	if node.is_svg_text_box() || node.is_svg_text_path_box() {
		return svg_text_bounding_box_for_hit_testing(node, state)
	}
	if path := used.computed_svg_path() {
		bounds := svg_path_bounds(path) or { return none }
		return painting.Rect{bounds.x, bounds.y, bounds.width, bounds.height}
	}
	if node.is_svg_image_box() || node.is_svg_foreign_object_box() {
		return painting.Rect{used.offset.x().to_double(), used.offset.y().to_double(), used.content_width().to_double(), used.content_height().to_double()}
	}
	mut bounds := ?painting.Rect(none)
	for child in node.children() {
		if (!child.is_svg_graphics_box() && !child.is_svg_svg_box()
			&& !child.is_svg_foreign_object_box()) || is_svg_resource_box(child) {
			continue
		}
		child_bounds := svg_dom_object_bounds(child, state) or { continue }
		child_styled := child.as_node_with_style() or { continue }
		child_used := state.try_get(child_styled) or { continue }
		mut transform := if child_used.has_computed_svg_transforms() {
			child_used.svg_local_transform()
		} else if child_element := svg_element_for_layout_node(child) {
			svg_element_attribute_transform(child_element)
		} else {
			svg.AffineTransform{}
		}
		if viewport_transform := child_used.svg_viewport_transform() {
			transform = transform.translated(child_used.offset.x().to_double(),
				child_used.offset.y().to_double()).multiply(viewport_transform)
		}
		mapped := svg_transformed_hit_bounds(child_bounds,
			[transform.a, transform.b, transform.c, transform.d, transform.e, transform.f]!)
		bounds = if current := bounds {
			x, y := math.min(current.x, mapped.x), math.min(current.y, mapped.y)
			painting.Rect{x, y, math.max(current.x + current.width, mapped.x + mapped.width) - x, math.max(current.y + current.height, mapped.y + mapped.height) - y}
		} else {
			mapped
		}
	}
	return bounds
}
