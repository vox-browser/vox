// Copyright (c) 2026-present, the Ladybird developers.
// SPDX-License-Identifier: BSD-2-Clause
module layout

import css
import os

const retain_line_clamp_walk = os.getenv('VOX_RETAIN_LINE_CLAMP_WALK') == '1'
const trace_line_clamp_walk = os.getenv('VOX_TRACE_LINE_CLAMP_WALK') == '1'

// try_get reads only this pass's pages. Without a clamp point or hidden
// content no new clips can arise, but reused boxes may still need a reset.
fn needs_line_clamp_commit(state &LayoutState) bool {
	for page in state.used_values_store.pages {
		if page == unsafe { nil } { continue }
		for entry in page.entries {
			if entry == unsafe { nil } { continue }
			used := unsafe { &UsedValues(entry) }
			rare := used.rare_ or { continue }
			if rare.has_line_clamp_point_ || rare.is_invisible_for_line_clamp_
				|| rare.clip_decided_by_parent_ != none {
				return true
			}
		}
	}
	return false
}

// Ladybird 715cb96bf184: commit the formatting context's clamp edge with
// layout geometry. A float keeps its size; only the part before that edge
// paints. Store the clip relative to the float's border box so retained paint
// projection can move the whole context without rediscovering its ancestry.
fn commit_line_clamp_edges(mut state LayoutState, root &Node) {
	if !retain_line_clamp_walk && !needs_line_clamp_commit(state) {
		if trace_line_clamp_walk { eprintln('Vox line clamp walk skipped') }
		return
	}
	if trace_line_clamp_walk { eprintln('Vox line clamp walk required') }
	commit_line_clamp_edges_in_subtree(mut state, root, none)
}

fn line_clamp_area_before_block_end(node &Node, state &LayoutState, used &UsedValues) css.CSSPixelRect {
	position := paint_cumulative_offset(node, state, used)
	// Keep ample room on the unbounded sides without saturating CSSPixels.
	extent := f64(css.css_pixels_max_dimension_value) / 4
	if node.computed_values().writing_mode() == .horizontal_tb {
		return css.CSSPixelRect.new(-extent, -extent, extent * 2,
			extent + position.y().to_double() + used.content_height().to_double())
	}
	if layout_block_axis_is_reverse(node.computed_values().writing_mode()) {
		return css.CSSPixelRect.new(position.x().to_double(), -extent,
			extent - position.x().to_double(), extent * 2)
	}
	return css.CSSPixelRect.new(-extent, -extent,
		extent + position.x().to_double() + used.content_width().to_double(), extent * 2)
}

fn commit_line_clamp_edges_in_subtree(mut state LayoutState, node &Node,
	ancestor_clip ?css.CSSPixelRect) {
	mut child_clip := ancestor_clip
	if styled := node.as_node_with_style() {
		if used := state.try_get(styled) {
			invisible := used.is_invisible_for_line_clamp()
			mut node_clip := ?css.CSSPixelRect(none)
			if invisible {
				node_clip = css.CSSPixelRect{}
			} else if node.is_floating() {
				if clip := ancestor_clip {
					position := paint_cumulative_offset(node, state, used)
					border_x := position.x().minus(used.padding_left).minus(used.border_left)
					border_y := position.y().minus(used.padding_top).minus(used.border_top)
					node_clip = css.CSSPixelRect{
						x: clip.x.minus(border_x)
						y: clip.y.minus(border_y)
						width: clip.width
						height: clip.height
					}
				}
			}
			if used.clip_decided_by_parent() != node_clip {
				mut writable := state.mutable_box_values(styled)
				writable.set_clip_decided_by_parent(node_clip)
			}
			if invisible { return }
			// Each independent formatting context owns its floats. In particular,
			// a float which clamps its own lines does not clip its own padding.
			if used.has_line_clamp_point() {
				child_clip = line_clamp_area_before_block_end(node, state, used)
			} else if creates_block_formatting_context(styled)
				|| !node.display().is_flow_inside() {
				child_clip = none
			}
		}
	}
	for child in node.children() {
		commit_line_clamp_edges_in_subtree(mut state, child, child_clip)
	}
}
