module layout

import css
import math
import os
import painting

const retain_containment_map = os.getenv('VOX_RETAIN_CONTAINMENT_MAP') == '1'
const containment_walk_diagnostics = os.getenv('VOX_CONTAINMENT_WALK_DIAGNOSTICS') == '1'

struct ChromiumFragmentOrigin {
	x f64
	y f64
	snap_x bool
	snap_y bool
	scale f64
}

// Round in the enclosing fragment's paint space. An unscaled axis keeps
// its inherited fraction through a scale or translation.
fn (origin ChromiumFragmentOrigin) adjustment(inherited painting.Point) painting.Point {
	return painting.Point{
		x: if origin.snap_x {
			math.floor((origin.x + inherited.x) * origin.scale + .5) / origin.scale - origin.x
		} else { inherited.x }
		y: if origin.snap_y {
			math.floor((origin.y + inherited.y) * origin.scale + .5) / origin.scale - origin.y
		} else { inherited.y }
	}
}

// Paint-containment fragments snap from the outer fragment inward. Carry the
// resulting translation separately so the DOM/layout rectangles stay exact.
fn chromium_contained_image_paint_adjustment(node &Node, state &LayoutState) painting.Point {
	parent := node.parent() or { return painting.Point{} }
	return chromium_contained_fragment_adjustment(parent, state)
}

// A fragment's overflow clip shares its own snapped origin; image content uses
// the fragment established by its ancestors.
fn chromium_contained_fragment_adjustment(node &Node, state &LayoutState) painting.Point {
	return chromium_fragment_origin_adjustment(node, state, false)
}

fn chromium_fragment_origin_adjustment(node &Node, state &LayoutState, include_transform_hints bool) painting.Point {
	if node.document().font_rendering_policy() != .chromium { return painting.Point{} }
	mut origins := []ChromiumFragmentOrigin{}
	if retain_containment_map {
		if !collect_fragment_origins_with_map(node, state, include_transform_hints, mut origins) { return painting.Point{} }
	} else {
		// As in paint_cumulative_offset, Brent's cycle check needs only a
		// checkpoint and a doubling window. Any cycle discards all origins.
		mut parent := unsafe { node }
		mut checkpoint := unsafe { node }
		mut window := u64(1)
		mut distance := u64(0)
		for {
			append_fragment_origin(parent, state, include_transform_hints, mut origins)
			parent = parent.parent() or { break }
			if voidptr(parent) == voidptr(checkpoint) { return painting.Point{} }
			distance++
			if distance == window {
				checkpoint = parent
				window *= 2
				distance = 0
			}
		}
		if containment_walk_diagnostics {
			eprintln('Vox containment walk nodes=${window + distance}')
		}
	}
	mut adjustment := painting.Point{}
	for index := origins.len - 1; index >= 0; index-- {
		adjustment = origins[index].adjustment(adjustment)
	}
	return adjustment
}

fn collect_fragment_origins_with_map(node &Node, state &LayoutState, include_transform_hints bool,
	mut origins []ChromiumFragmentOrigin) bool {
	mut seen := map[u64]bool{}
	mut parent := unsafe { node }
	for {
		key := u64(voidptr(parent))
		if key in seen { return false }
		seen[key] = true
		append_fragment_origin(parent, state, include_transform_hints, mut origins)
		parent = parent.parent() or { break }
	}
	return true
}

@[inline]
fn append_fragment_origin(parent &Node, state &LayoutState, include_transform_hints bool,
	mut origins []ChromiumFragmentOrigin) {
	styled := parent.as_node_with_style() or { return }
	reset := parent.has_paint_containment()
		|| (include_transform_hints && chromium_transform_hint_resets_paint_origin(parent))
	computed := styled.computed_values()
	if !reset && (computed_transform_is_none(computed) || !parent.is_transformable()) { return }
	used := state.try_get(styled) or { return }
	mut snap_x := reset
	mut snap_y := reset
	if !reset {
		matrix := css.resolve_computed_transform_4x4_matrix(computed, used.border_box_width().to_double(),
			used.border_box_height().to_double()) or { return }
		snap_x, snap_y = chromium_box_transform_axes(parent, matrix)
		if !snap_x && !snap_y { return }
	}
	position := paint_cumulative_offset(parent, state, used)
	origins << ChromiumFragmentOrigin{
		x: position.x().to_double() - used.padding_left.to_double() - used.border_left.to_double()
		y: position.y().to_double() - used.padding_top.to_double() - used.border_top.to_double()
		snap_x: snap_x
		snap_y: snap_y
		scale: chromium_paint_pixel_scale(voidptr(parent))
	}
}
