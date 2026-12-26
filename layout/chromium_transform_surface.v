module layout

import css
import dom

// Keep the foreground's independent raster origin without making a transform
// hint hide the page from a descendant's backdrop filter.
fn chromium_surface_passes_backdrop(box &BlockBox) bool {
	if box.layout_handle == unsafe { nil } || box.filters().filter.has_filters() { return false }
	// The box's own filter is its first draw. Once drawn it becomes the
	// backdrop root for the children, even if its result is transparent.
	if box.filters().backdrop_filter.has_filters() { return true }
	node := unsafe { &Node(box.layout_handle) }
	computed := node.computed_values()
	hint := computed.will_change()
	return computed.isolation() != .isolate && computed.clip_path() == none
		&& computed.mask() == none && computed.mask_image() == none
		&& !hint.has_property(.opacity) && !hint.has_property(.filter)
		&& !hint.has_property(.backdrop_filter) && !hint.has_property(.mix_blend_mode)
		&& !hint.has_property(.clip_path) && !hint.has_property(.mask_image)
		&& !chromium_compositor_animation_properties(node).opacity
}

// Blink retains a composited surface for opacity/transform will-change hints and for
// non-perspective 3D operations even when their matrix is affine. Painting the
// descendants in a single ancestor picture changes their premultiplied rounding.
// See CompositingReasonFinder's will-change and 3D transform reasons.
fn chromium_transform_needs_surface(node &Node) bool {
	if node.document().font_rendering_policy() != .chromium {
		return false
	}
	computed := node.computed_values()
	// Backdrop filters are compositor effects in Blink, including a blur over
	// a uniform backdrop. Their foreground picture has its own raster origin.
	if computed.backdrop_filter().has_filters() { return true }
	animation := chromium_compositor_animation_properties(node)
	if animation.opacity || (animation.transform && node.is_transformable()) { return true }
	if chromium_will_change_transform_needs_surface(node) {
		return true
	}
	if !node.is_transformable() { return false }
	value := computed.typed_property_value(.transform) or { return false }
	if value is css.StyleValueList {
		for operation in value.values() {
			if operation is css.TransformationStyleValue {
				if operation.transform_function() in [.matrix3d, .translate3d, .translate_z, .scale3d,
					.scale_z, .rotate3d, .rotate_x, .rotate_y] {
					return true
				}
			}
		}
	}
	return false
}

fn chromium_compositor_animation_properties(node &Node) css.CompositorAnimationProperties {
	if node.document().font_rendering_policy() != .chromium {
		return css.CompositorAnimationProperties{}
	}
	if generator := node.pseudo_element_generator() {
		return css.compositor_animation_properties(dom.AbstractElement.new(generator,
			dom_pseudo_element_for_layout_node(node.generated_for_pseudo_element())))
	}
	dom_node := node.dom_node() or { return css.CompositorAnimationProperties{} }
	element := dom_node.as_element() or { return css.CompositorAnimationProperties{} }
	return css.compositor_animation_properties(dom.AbstractElement.new(element, none))
}

fn chromium_will_change_transform_needs_surface(node &Node) bool {
	will_change := node.computed_values().will_change()
	transform_hint := node.is_transformable() && (will_change.has_property(.transform) || will_change.has_property(.translate)
		|| will_change.has_property(.rotate) || will_change.has_property(.scale)
		|| will_change.has_property(.perspective) || will_change.has_property(.transform_style))
	if !will_change.has_property(.opacity) && !transform_hint {
		return false
	}
	// Blink suppresses these hints under will-change: contents. Check DOM
	// flat-tree ancestry too: display: contents ancestors have no layout node.
	if will_change.has_contents() { return false }
	if dom_node := node.dom_node() {
		mut ancestor := dom_node.flat_tree_parent_element()
		for ancestor != none {
			current := ancestor or { break }
			if style := css.computed_properties_for_element(current) {
				if style.will_change().has_contents() { return false }
			}
			ancestor = current.as_node().flat_tree_parent_element()
		}
	} else {
		mut ancestor := node.parent()
		for ancestor != none {
			current := ancestor or { break }
			if current.has_style() && current.computed_values().will_change().has_contents() {
				return false
			}
			ancestor = current.parent()
		}
	}
	return true
}
