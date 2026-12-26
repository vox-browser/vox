module layout

import css
import dom
import html
import painting
import svg

// Resolve a single SVG shape directly in the HTML border box. Attaching
// the resource as a layout child would make it participate in flex/grid.
fn html_svg_clip_path(node &Node, computed &css.ComputedValues, reference string,
	border LayoutRect) ?painting.ClipPathVisualData {
	document := node.document()
	if !reference.starts_with('#') && reference.all_before('#') != document.url.serialize().all_before('#') {
		return none
	}
	fragment := svg_resource_fragment_for_property(computed, .clip_path)?
	target := svg_resource_target_in_tree_scope(node, document, fragment)?
	if !target.is_svg_element() || target.local_name() != 'clipPath'
		|| target.get_attribute_value('clipPathUnits') != 'objectBoundingBox'
		|| layout_node_has_dom_ancestor(node, target) {
		return none
	}
	// Track the resource even if its current geometry is empty. A later
	// change to the definition must invalidate every referring box.
	owner := node.dom_node()?
	referencing := owner.as_element()?
	mut resource := unsafe { &dom.Element(target) }
	resource.register_svg_resource_box_referencing_element(referencing)
	mut shape := ?&dom.Element(none)
	for child in target.as_node().children_as_vector() {
		element := child.as_element() or { continue }
		if element.local_name() in ['title', 'desc', 'metadata'] { continue }
		// Multiple shapes require a union mask, not a concatenated path.
		if shape != none || !element.is_svg_element()
			|| element.local_name() !in ['rect', 'circle', 'ellipse', 'path', 'polygon', 'polyline'] {
			return none
		}
		shape = element
	}
	element := shape or { return painting.ClipPathVisualData{} }
	mut rule := painting.WindingRule.nonzero
	if style := css.computed_properties_for_element(element) {
		if style.display().is_none() || style.visibility() != .visible {
			return painting.ClipPathVisualData{}
		}
		if style.clip_rule() == .evenodd { rule = .even_odd }
	} else if element.get_attribute_value('clip-rule') == 'evenodd' {
		rule = .even_odd
	}
	// Only the shape's own attributes define its geometry. Descendants
	// (such as animation elements) are not additional clip components.
	mut attributes := map[string]string{}
	for name in element.get_attribute_names() {
		attributes[name] = element.get_attribute_value(name)
	}
	geometry := svg.geometry_path(svg.Element{ tag: element.local_name(), attributes: attributes }, 1, 1)
	local := html.canvas_gfx_path_from_svg_path_with_precision(geometry,
		document.font_rendering_policy() == .chromium)
	matrix := svg.AffineTransform{}.translated(border.x, border.y).scaled(border.width,
		border.height).multiply(svg_element_attribute_transform(target)).multiply(svg_element_attribute_transform(element))
	path := local.copy_transformed(html.CanvasAffineTransform{
		a: matrix.a
		b: matrix.b
		c: matrix.c
		d: matrix.d
		e: matrix.e
		f: matrix.f
	})
	clip := painting_clip_path_from_canvas_path(path, rule)
	bounds := painting_clip_path_bounds(clip) or { return painting.ClipPathVisualData{} }
	return painting.ClipPathVisualData{
		...clip
		bounding_rect: compatibility_enclosing_int_rect(LayoutRect{bounds.x, bounds.y, bounds.width, bounds.height})
	}
}
