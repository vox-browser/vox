// Copyright (c) 2026, Ladybird contributors
// Copyright (c) 2026-present, the Ladybird developers.
//
// SPDX-License-Identifier: BSD-2-Clause

module layout

import css
import os

const repeat_intrinsic_source_lookup = os.getenv('VOX_REPEAT_INTRINSIC_SOURCE_LOOKUP') == '1'
const trace_intrinsic_source_lookup = os.getenv('VOX_TRACE_INTRINSIC_SOURCE_LOOKUP') == '1'
const share_column_flex_intrinsic_heights = os.getenv('VOX_LAYOUT_SPLIT_COLUMN_FLEX_INTRINSIC_HEIGHTS') != '1'
const verify_column_flex_intrinsic_heights = os.getenv('VOX_LAYOUT_VERIFY_COLUMN_FLEX_INTRINSIC_HEIGHTS') == '1'

enum IntrinsicSizeDimension {
	width
	height
}

enum IntrinsicConstraintKind {
	minimum
	preferred_or_maximum
}

struct ReplacedMaxContentSizeConstraints {
	definite_size_in_ratio_determining_axis ?CSSPixels
	minimum_width                           ?CSSPixels
	minimum_height                          ?CSSPixels
}

// Intrinsic grid sizing can transfer an aspect ratio before block-axis border
// metrics have been copied into LayoutState. The borders are already definite
// in computed style, while padding has been resolved in the box state.
fn intrinsic_aspect_ratio_edges(box &Box, box_state &UsedValues, width bool) CSSPixels {
	computed := box.computed_values()
	if computed.box_sizing_for_aspect_ratio() != .border_box {
		return CSSPixels.new(0)
	}
	if width {
		return css_px(resolve_used_border_width(computed, .border_left_width)).plus(box_state.padding_left).plus(box_state.padding_right).plus(css_px(resolve_used_border_width(computed,
			.border_right_width)))
	}
	return css_px(resolve_used_border_width(computed, .border_top_width)).plus(box_state.padding_top).plus(box_state.padding_bottom).plus(css_px(resolve_used_border_width(computed,
		.border_bottom_width)))
}

fn intrinsic_content_height_from_aspect_ratio(box &Box, box_state &UsedValues, content_width CSSPixels) CSSPixels {
	ratio := box.preferred_aspect_ratio() or { return CSSPixels.new(0) }
	if box.computed_values().box_sizing_for_aspect_ratio() != .border_box {
		return content_width.divided_by_fraction(ratio)
	}
	border_box_width := content_width.plus(intrinsic_aspect_ratio_edges(box, box_state,
		true))
	border_box_height := border_box_width.divided_by_fraction(ratio)
	return css_pixels_max(CSSPixels.new(0), border_box_height.minus(intrinsic_aspect_ratio_edges(box,
		box_state, false)))
}

fn intrinsic_content_width_from_aspect_ratio(box &Box, box_state &UsedValues, content_height CSSPixels) CSSPixels {
	ratio := box.preferred_aspect_ratio() or { return CSSPixels.new(0) }
	if box.computed_values().box_sizing_for_aspect_ratio() != .border_box {
		return content_height.times_fraction(ratio)
	}
	border_box_height := content_height.plus(intrinsic_aspect_ratio_edges(box, box_state,
		false))
	border_box_width := border_box_height.times_fraction(ratio)
	return css_pixels_max(CSSPixels.new(0), border_box_width.minus(intrinsic_aspect_ratio_edges(box,
		box_state, true)))
}

// Resolve a length-percentage constraint for max-content measurement. Inline
// percentages are cyclic in an intrinsic inline contribution. Block-axis
// percentages can still resolve when the containing block has a definite
// height, as in an explicitly sized grid container.
fn resolve_replaced_max_content_constraint(node &Node, box_state &UsedValues, size css.Size, dimension IntrinsicSizeDimension, kind IntrinsicConstraintKind) ?CSSPixels {
	if !size.is_length_percentage() {
		return none
	}
	mut percentage_basis := CSSPixels.new(0)
	if size.contains_percentage() {
		if dimension == .width {
			if kind == .preferred_or_maximum {
				return none
			}
		} else if containing := box_state.containing_block_used_values() {
			if containing.has_definite_height() {
				percentage_basis = containing.content_height()
			} else if kind == .preferred_or_maximum {
				return none
			}
		} else if kind == .preferred_or_maximum {
			return none
		}
	}
	return resolve_layout_content_size(node, size, percentage_basis, box_state, dimension == .width)
}

// CSS Sizing 3 defines a max-content fallback for replaced elements that lack
// a natural size in the queried dimension. Preferred ratios transfer definite
// sizes and minimums before falling back to the initial containing block.
fn max_content_size_for_replaced_element_without_natural_size(box &Box, natural_size css.SizeWithAspectRatio, box_state &UsedValues, dimension IntrinsicSizeDimension, constraints ReplacedMaxContentSizeConstraints) ?CSSPixels {
	node := unsafe { &Node(box) }
	is_width := dimension == .width
	if !node.is_replaced_box() || (if is_width {
		natural_size.has_width()
	} else {
		natural_size.has_height()
	}) {
		return none
	}

	// SVG Integration keeps a missing outer SVG dimension automatic while the
	// other natural dimension and viewBox ratio determine its intrinsic size.
	if node.is_svg_svg_box() && natural_size.has_aspect_ratio() {
		if is_width {
			if natural_height := natural_size.height {
				return natural_height.times_fraction(natural_size.aspect_ratio or {
					return none
				})
			}
		} else if natural_width := natural_size.width {
			return natural_width.divided_by_fraction(natural_size.aspect_ratio or {
				return none
			})
		}
	}

	if box.has_preferred_aspect_ratio() {
		if definite_opposite_size := constraints.definite_size_in_ratio_determining_axis {
			return if is_width {
				intrinsic_content_width_from_aspect_ratio(box, box_state, definite_opposite_size)
			} else {
				intrinsic_content_height_from_aspect_ratio(box, box_state, definite_opposite_size)
			}
		}

		mut size_from_min_width := ?CSSPixels(none)
		if minimum_width := constraints.minimum_width {
			size_from_min_width = if is_width {
				minimum_width
			} else {
				intrinsic_content_height_from_aspect_ratio(box, box_state, minimum_width)
			}
		} else {
			min_width := box.computed_values().size_value(.min_width)
			if min_width.is_length_percentage() && !min_width.contains_percentage() {
				inline_size := min_width.to_px(layout_length_resolution_context(node), CSSPixels.new(0))
				size_from_min_width = if is_width {
					inline_size
				} else {
					intrinsic_content_height_from_aspect_ratio(box, box_state, inline_size)
				}
			}
		}

		mut size_from_min_height := ?CSSPixels(none)
		if minimum_height := constraints.minimum_height {
			size_from_min_height = if is_width {
				intrinsic_content_width_from_aspect_ratio(box, box_state, minimum_height)
			} else {
				minimum_height
			}
		} else {
			min_height := box.computed_values().size_value(.min_height)
			if min_height.is_length_percentage() && !min_height.contains_percentage() {
				block_size := min_height.to_px(layout_length_resolution_context(node), CSSPixels.new(0))
				size_from_min_height = if is_width {
					intrinsic_content_width_from_aspect_ratio(box, box_state, block_size)
				} else {
					block_size
				}
			}
		}

		if minimum_width := size_from_min_width {
			if minimum_height := size_from_min_height {
				return css_pixels_max(minimum_width, minimum_height)
			}
			return minimum_width
		}
		if minimum_height := size_from_min_height {
			return minimum_height
		}

		initial_inline_size := CSSPixels.nearest_value_for(node.document().layout_viewport_rect().width)
		return if is_width {
			initial_inline_size
		} else {
			intrinsic_content_height_from_aspect_ratio(box, box_state, initial_inline_size)
		}
	}

	if is_width {
		if minimum_width := constraints.minimum_width {
			// Image decoders expose their 300px fallback as a natural width in
			// upstream. The translated SVG image path reaches this generic helper
			// instead, so a cyclic zero minimum must not suppress that fallback.
			if !box.computed_values().size_value(.min_width).contains_percentage() {
				return minimum_width
			}
		}
	}
	minimum := if is_width {
		box.computed_values().size_value(.min_width)
	} else {
		box.computed_values().size_value(.min_height)
	}
	if minimum.is_length_percentage() && !minimum.contains_percentage() {
		return minimum.to_px(layout_length_resolution_context(node), CSSPixels.new(0))
	}
	return if is_width { CSSPixels.new(300) } else { CSSPixels.new(150) }
}

// CSS Sizing 3 intrinsic sizes: a definite constraint in the opposite axis
// transfers through a replaced element's preferred aspect ratio before its
// natural width is used as the intrinsic inline contribution.
fn calculate_transferred_width_for_replaced_element(mut state LayoutState, box &Box) ?CSSPixels {
	node := unsafe { &Node(box) }
	if !node.is_replaced_box() || !box.has_preferred_aspect_ratio() {
		return none
	}
	computed := box.computed_values()
	if !computed.size_value(.width).is_auto() {
		return none
	}
	computed_height := computed.size_value(.height)
	has_opposite_constraint := computed.size_value(.min_height).is_length() || computed.size_value(.max_height).is_length()
	if (computed_height.is_auto() || computed_height.is_intrinsic_sizing_constraint()) && !has_opposite_constraint {
		return none
	}
	styled := node.as_node_with_style() or { return none }
	box_state := state.get(styled)
	available_space := box_state.available_inner_space_or_constraints_from(AvailableSpace.new(
		AvailableSize.make_max_content(), AvailableSize.make_indefinite()))
	if should_treat_height_as_auto(state, box, available_space) && !has_opposite_constraint {
		return none
	}
	return compute_replaced_size(box, replaced_available_space_with_percentage_height_basis(state,
		box, available_space)).width()
}

// FormattingContext::calculate_min_content_width() and
// calculate_max_content_width(). Intrinsic measurement is a real subtree
// layout in a throwaway LayoutState; it must not read geometry left behind by
// the normal layout pass.
fn calculate_min_content_width(mut state LayoutState, box &Box) CSSPixels {
	mark_sized_by_ancestor_measurement(unsafe { &Node(box) }, .min_content_width)
	node := unsafe { &Node(box) }
	computed := box.computed_values()
	width := computed.size_value(.width)
	if node.is_replaced_box() && (width.contains_percentage()
		|| computed.size_value(.max_width).contains_percentage()) {
		// Cyclic preferred/max sizes compress replaced min-content
		// contributions through the minimum, including calc() percentages.
		// The minimum itself resolves percentages against zero.
		minimum := computed.size_value(.min_width)
		if !minimum.is_length_percentage() { return CSSPixels.new(0) }
		styled := node.as_node_with_style() or { return CSSPixels.new(0) }
		return calculate_inner_width(mut state, box, state.get(styled),
			AvailableSize.make_min_content(), minimum)
	}
	if node.resolves_cyclic_percentages_like_replaced_box() && width.contains_percentage() {
		styled := node.as_node_with_style() or { return CSSPixels.new(0) }
		return resolve_layout_content_size(node, width, CSSPixels.new(0), state.get(styled), true) or {
			CSSPixels.new(0)
		}
	}
	if transferred_width := calculate_transferred_width_for_replaced_element(mut state, box) {
		return transferred_width
	}
	auto_size := box.auto_content_box_size()
	if auto_width := auto_size.width {
		return auto_width
	}
	if node.is_replaced_box() && !box.has_preferred_aspect_ratio() {
		styled := node.as_node_with_style() or { return CSSPixels.new(0) }
		if fallback_width := max_content_size_for_replaced_element_without_natural_size(box,
			auto_size, state.get(styled), .width, ReplacedMaxContentSizeConstraints{}) {
			return fallback_width
		}
	}
	// An outer SVG's descendants do not become its intrinsic contribution when
	// its own height and viewBox ratio determine the missing natural width.
	if node.is_svg_svg_box() {
		if intrinsic_height := box.auto_content_box_size().height {
			if intrinsic_ratio := box.auto_content_box_size().aspect_ratio {
				return intrinsic_height.times_fraction(intrinsic_ratio)
			}
		}
	}
	if !node.has_children() {
		return CSSPixels.new(0)
	}
	mut mutable_box := unsafe { &Box(box) }
	mut cache := mutable_box.cached_intrinsic_sizes()
	height_basis := intrinsic_width_inline_height_basis(state, box, mut cache)
	repeat_adjustment := intrinsic_width_repeat_adjustment(state,box)
	if cached := cache.min_content_width {
		if cache.min_content_width_height_ == height_basis && cache.min_content_width_repeat_adjustment_==repeat_adjustment { return cached }
	}
	result := calculate_content_width_with_constraint(mut state, box, .min_content)
	cache = mutable_box.cached_intrinsic_sizes()
	cache.min_content_width = result
	cache.min_content_width_height_ = height_basis
	cache.min_content_width_repeat_adjustment_=repeat_adjustment
	return result
}

fn calculate_max_content_width(mut state LayoutState, box &Box) CSSPixels {
	mark_sized_by_ancestor_measurement(unsafe { &Node(box) }, .max_content_width)
	auto_size := box.auto_content_box_size()
	if transferred_width := calculate_transferred_width_for_replaced_element(mut state, box) {
		return transferred_width
	}
	if auto_width := auto_size.width {
		return auto_width
	}
	node := unsafe { &Node(box) }
	// SVG Integration keeps a missing outer <svg> dimension automatic while
	// exposing the other dimension and its viewBox ratio as intrinsic sizing
	// properties. CSS2 replaced sizing derives that missing width from the
	// intrinsic height before the generic no-natural-size fallback runs.
	if node.is_svg_svg_box() {
		if intrinsic_height := auto_size.height {
			if intrinsic_ratio := auto_size.aspect_ratio {
				return intrinsic_height.times_fraction(intrinsic_ratio)
			}
		}
	}
	styled := node.as_node_with_style() or { return CSSPixels.new(0) }
	box_state := state.get(styled)
	// Only replaced boxes consume the natural-size fallback constraints.
	if node.is_replaced_box() {
		mut definite_height := ?CSSPixels(none)
		if node.is_replaced_box() && !auto_size.has_height() && box_state.has_definite_height() {
			definite_height = box_state.content_height()
		}
		minimum_width := resolve_replaced_max_content_constraint(node, box_state,
			box.computed_values().size_value(.min_width), .width, .minimum)
		minimum_height := resolve_replaced_max_content_constraint(node, box_state,
			box.computed_values().size_value(.min_height), .height, .minimum)
		constraints := ReplacedMaxContentSizeConstraints{
			definite_size_in_ratio_determining_axis: definite_height
			minimum_width: minimum_width
			minimum_height: minimum_height
		}
		if max_content_width := max_content_size_for_replaced_element_without_natural_size(box,
			auto_size, box_state, .width, constraints) {
			if definite_height == none && box.has_preferred_aspect_ratio() {
				if maximum_height := resolve_replaced_max_content_constraint(node, box_state,
					box.computed_values().size_value(.max_height), .height,
					.preferred_or_maximum) {
					mut transferred_minimum := ?CSSPixels(none)
					if definite_minimum_height := minimum_height {
						mut transferred := intrinsic_content_width_from_aspect_ratio(box,
							box_state, definite_minimum_height)
						if preferred_width := resolve_replaced_max_content_constraint(node,
							box_state, box.computed_values().size_value(.width), .width,
							.preferred_or_maximum) {
							transferred = css_pixels_min(transferred, preferred_width)
						}
						if maximum_width := resolve_replaced_max_content_constraint(node,
							box_state, box.computed_values().size_value(.max_width), .width,
							.preferred_or_maximum) {
							transferred = css_pixels_min(transferred, maximum_width)
						}
						transferred_minimum = transferred
					}

					mut transferred_maximum := intrinsic_content_width_from_aspect_ratio(box,
						box_state, maximum_height)
					if preferred_width := resolve_replaced_max_content_constraint(node, box_state,
						box.computed_values().size_value(.width), .width,
						.preferred_or_maximum) {
						transferred_maximum = css_pixels_max(transferred_maximum, preferred_width)
					}
					if definite_minimum_width := minimum_width {
						transferred_maximum = css_pixels_max(transferred_maximum,
							definite_minimum_width)
					}
					if transferred := transferred_minimum {
						transferred_maximum = css_pixels_max(transferred_maximum, transferred)
					}
					return css_pixels_min(max_content_width, transferred_maximum)
				}
			}
			return max_content_width
		}
	}
	if !node.has_children() {
		return CSSPixels.new(0)
	}
	mut mutable_box := unsafe { &Box(box) }
	mut cache := mutable_box.cached_intrinsic_sizes()
	height_basis := intrinsic_width_inline_height_basis(state, box, mut cache)
	repeat_adjustment := intrinsic_width_repeat_adjustment(state,box)
	if cached := cache.max_content_width {
		if cache.max_content_width_height_ == height_basis && cache.max_content_width_repeat_adjustment_==repeat_adjustment { return cached }
	}
	result := calculate_content_width_with_constraint(mut state, box, .max_content)
	cache = mutable_box.cached_intrinsic_sizes()
	cache.max_content_width = result
	cache.max_content_width_height_ = height_basis
	cache.max_content_width_repeat_adjustment_=repeat_adjustment
	return result
}

// FormattingContext::should_treat_max_width_as_none(). In particular, a
// cyclic percentage max-width behaves as none for max-content and for a
// non-replaced box's min-content size. A replaced box's min-content maximum
// instead resolves against zero.
fn should_treat_max_width_as_none(state &LayoutState, box &Node, available_width AvailableSize) bool {
	max_width := box.computed_values().size_value(.max_width)
	if max_width.is_stretch() && !available_width.is_definite() { return true }
	if max_width.is_none() {
		return true
	}
	if available_width.is_max_content() && max_width.is_max_content() {
		return true
	}
	if max_width.contains_percentage() {
		if available_width.is_max_content() {
			return true
		}
		if available_width.is_min_content() {
			return !box.is_replaced_box()
		}
		mut containing_block := box.containing_block()
		for containing_block != none {
			candidate := unsafe { &Node(containing_block or { break }) }
			if !candidate.is_anonymous() || candidate.display().is_table_cell() {
				break
			}
			containing_block = candidate.containing_block()
		}
		containing := containing_block or { return true }
		containing_styled := unsafe { &Node(containing) }.as_node_with_style() or { return true }
		containing_values := state.try_get(containing_styled) or { return true }
		if !containing_values.has_definite_width() {
			return true
		}
	}
	if max_width.is_fit_content() && available_width.is_intrinsic_sizing_constraint() {
		return true
	}
	if max_width.is_max_content() && available_width.is_max_content() {
		return true
	}
	if max_width.is_min_content() && available_width.is_min_content() {
		return true
	}
	return false
}

// Intrinsic-sizing throwaway states must contain the full containing-block
// chain. An abspos descendant can select an ancestor above the measured
// subtree root as its containing block.
fn populate_intrinsic_containing_block_chain(mut throwaway LayoutState, mut source LayoutState, node &Node) {
	mut ancestor := node.containing_block()
	for ancestor != none {
		ancestor_node := ancestor or { break }
		ancestor_styled := unsafe { &Node(ancestor_node) }.as_node_with_style() or { break }
		if repeat_intrinsic_source_lookup {
			if source.try_get(ancestor_styled) == none { break }
			throwaway.populate_node_from(mut source, ancestor_styled)
		} else {
			index := ancestor_styled.layout_index()
			mut resolved := source.used_values_store.find(index)
			if resolved == unsafe { nil } { break }
			throwaway.populate_resolved_node_from(source, index, mut resolved)
			if trace_intrinsic_source_lookup { eprintln('Vox layout: copied resolved ancestor') }
		}
		ancestor = unsafe { &Node(ancestor_node) }.containing_block()
	}
}

// Anonymous table fixup and hoisted abspos boxes can give a descendant a
// containing block outside the measured subtree even when that containing
// block is not on the subtree root's own chain. Seed every such external
// containing block before intrinsic traversal begins.
fn populate_intrinsic_external_containing_blocks(mut throwaway LayoutState, mut source LayoutState, subtree_root &Node, node &Node) {
	if try_populate_intrinsic_external_blocks_with_visits(mut throwaway, mut source, subtree_root, node) { return }
	mut visited := map[u32]bool{}
	populate_intrinsic_external_containing_blocks_once(mut throwaway, mut source, subtree_root, node, mut visited)
}

fn populate_intrinsic_external_containing_blocks_once(mut throwaway LayoutState, mut source LayoutState, subtree_root &Node, node &Node, mut visited map[u32]bool) {
	mut containing_block := node.containing_block()
	for containing_block != none {
		candidate_box := containing_block or { break }
		candidate := unsafe { &Node(candidate_box) }
		// Each containing block has one fixed ancestor chain during this probe.
		// Shared chains were fully seeded on their first visit; walking them for
		// every descendant otherwise repeats ancestry tests at every depth.
		index := candidate_box.layout_index()
		if visited[index] { break }
		visited[index] = true
		if !subtree_root.is_inclusive_ancestor_of(candidate) {
			if styled := candidate.as_node_with_style() {
				if throwaway.try_get(styled) == none {
					// The source formatting context may not have visited this
					// external containing block yet. LayoutState::get_mutable()
					// creates it lazily in LibWeb too; requiring an existing entry
					// leaves positioned table rows absent while measuring a cell.
					throwaway.populate_node_from(mut source, styled)
				}
			}
		}
		containing_block = candidate.containing_block()
	}
	for child in node.children() {
		populate_intrinsic_external_containing_blocks_once(mut throwaway, mut source, subtree_root, child, mut visited)
	}
}

fn calculate_content_width_with_constraint(mut source_state LayoutState, box &Box, constraint SizeConstraint) CSSPixels {
	mark_sized_by_ancestor_measurement(unsafe { &Node(box) }, .content_width)
	box_node := unsafe { &Node(box) }
	box_styled := box_node.as_node_with_style() or { return CSSPixels.new(0) }
	mut throwaway := source_state.new_measurement_for_subtree(box_styled)
	defer { throwaway.release_measurement() }
	populate_intrinsic_containing_block_chain(mut throwaway, mut source_state, box_node)
	populate_intrinsic_external_containing_blocks(mut throwaway, mut source_state, box_node, box_node)
	mut box_state := throwaway.get_mutable(box_styled)
	if source := source_state.try_get(box_styled) {
		if basis := source.box_model_percentage_basis() { box_state.set_box_model_percentage_basis(basis) }
	}
	if containing := box_node.containing_block() {
		box_state.set_containing_block_used_values(throwaway.get_mutable(unsafe { &NodeWithStyle(containing) }))
	}
	if containing := box_state.containing_block_used_values() {
		resolve_box_model_edges(box_node.computed_values(), mut box_state, containing.content_width().to_double())
	} else {
		resolve_box_model_edges(box_node.computed_values(), mut box_state, 0)
	}
	// The measured inline axis is indefinite; the independently resolved
	// block axis remains a valid input to percentage and aspect-ratio sizing.
	if source := source_state.try_get(box_styled) {
		if source.has_definite_height() {
			box_state.set_content_height(source.content_height())
			box_state.set_has_definite_height(true)
		}
	}
	box_state.width_constraint = constraint
	box_state.set_indefinite_content_width()
	available_width := if constraint == .min_content {
		AvailableSize.make_min_content()
	} else {
		AvailableSize.make_max_content()
	}
	available_height := if box_state.has_definite_height() {
		AvailableSize.make_definite(box_state.content_height())
	} else {
		AvailableSize.make_indefinite()
	}

	if box_node.display().is_table_inside() {
		percentage_basis := if containing := box_state.containing_block_used_values() {
			containing.content_width()
		} else {
			CSSPixels.new(0)
		}
		return calculate_table_grid_intrinsic_width(mut throwaway, box_node, percentage_basis, constraint)
	}
	if box_node.display().is_flex_inside() && !(box_node.is_fieldset_box() && grid_is_vertical(box_node)) {
		return calculate_intrinsic_flex_width(mut throwaway, box_node, constraint)
	}
	if box_node.display().is_grid_inside() {
		if !box_node.is_svg_svg_box() && !box_node.is_fieldset_box() {
			return clamp_to_max_dimension_value(measure_grid_intrinsic_width(mut throwaway,
				box_node, mut box_state, AvailableSpace.new(available_width, available_height)))
		}
		result := layout_inside_independent_formatting_context(mut throwaway, box_node, mut box_state, AvailableSpace.new(available_width, available_height))
		return clamp_to_max_dimension_value(result.automatic_content_width)
	}
	if multicol := layout_vertical_multicol_atomic_blocks(mut throwaway,box_node,mut box_state,.intrinsic_sizing,AvailableSpace.new(available_width,available_height)) { return multicol.automatic_content_width }
 if grid_is_vertical(box_node) && !box_node.children_are_inline() {
  return layout_inside_independent_formatting_context_with_mode(mut throwaway,box_node,mut box_state,.intrinsic_sizing,AvailableSpace.new(available_width,available_height)).automatic_content_width
 }
	if box_node.children_are_inline() {
		if block_container := box_node.as_block_container() {
			measured_width := measure_disposable_inline_width(mut throwaway, block_container, mut box_state, AvailableSpace.new(available_width, available_height))
			// InlineFormattingContext asks its parent BFC for automatic width so
			// floated inline-level children participate. The standalone intrinsic
			// context has no parent object, so include those children explicitly.
			// In max-content sizing, adjacent floats occupy one row and contribute
			// their combined width. This is what lets an auto-width abspos menu made
			// entirely of floated list items shrink-wrap to the whole menu rather
			// than to its widest item.
			// Keep the resulting float width separate from the line width: a line
			// after a short float does not overlap it and must not inherit its width.
			mut automatic_width := measured_width
			mut left_floating_width := CSSPixels.new(0)
			mut right_floating_width := CSSPixels.new(0)
			for child in box_node.children() {
				if !child.is_floating() {
					continue
				}
				child_box := child.as_box() or { continue }
				contribution := intrinsic_outer_width_contribution(mut throwaway, child_box, constraint)
				if constraint == .max_content {
					clear := child.computed_values().clear()
					direction := box_node.computed_values().direction()
					if clear_applies_to_float(clear, .left, direction) {
						left_floating_width = CSSPixels.new(0)
					}
					if clear_applies_to_float(clear, .right, direction) {
						right_floating_width = CSSPixels.new(0)
					}
					if float_side_is_left(child.computed_values().float_(), direction) {
						left_floating_width = left_floating_width.plus(contribution)
					} else {
						right_floating_width = right_floating_width.plus(contribution)
					}
					automatic_width = css_pixels_max(automatic_width, left_floating_width.plus(right_floating_width))
				} else {
					automatic_width = css_pixels_max(automatic_width, contribution)
				}
			}
			// Interrupting blocks are laid out by the parent BFC between lines;
			// under intrinsic available space an auto-width block takes its
			// intrinsic width, and its line's inline length is its margin box.
			for interrupting_block in inline_flow_interrupting_blocks(box_node) {
				block_box := interrupting_block.as_box() or { continue }
				automatic_width = css_pixels_max(automatic_width,
					intrinsic_outer_width_contribution(mut throwaway, block_box, constraint))
			}
			return clamp_to_max_dimension_value(automatic_width)
		}
	}

	// BlockFormattingContext::automatic_content_width() is the greatest
	// child width when the root has block children. Its float-side state keeps
	// the occupied widths of left and right floats on the same row, so a
	// max-content measurement includes adjacent floats rather than only the
	// widest individual float.
	mut greatest := CSSPixels.new(0)
	mut left_floating_width := CSSPixels.new(0)
	mut right_floating_width := CSSPixels.new(0)
	for child in box_node.children() {
		if child.is_absolutely_positioned() {
			continue
		}
		child_box := child.as_box() or { continue }
		contribution := intrinsic_outer_width_contribution(mut throwaway, child_box, constraint)
		if child.is_floating() {
			if constraint == .max_content {
				clear := child.computed_values().clear()
				direction := box_node.computed_values().direction()
				if clear_applies_to_float(clear, .left, direction) {
					left_floating_width = CSSPixels.new(0)
				}
				if clear_applies_to_float(clear, .right, direction) {
					right_floating_width = CSSPixels.new(0)
				}
				if float_side_is_left(child.computed_values().float_(), direction) {
					left_floating_width = left_floating_width.plus(contribution)
				} else {
					right_floating_width = right_floating_width.plus(contribution)
				}
				greatest = css_pixels_max(greatest, left_floating_width.plus(right_floating_width))
			} else {
				greatest = css_pixels_max(greatest, contribution)
			}
			continue
		}
		greatest = css_pixels_max(greatest, contribution)
	}
	// A table wrapper's intrinsic size is the border-edge size of its table
	// grid. The generic block-child contribution above already includes the
	// grid's content measure; add the table-owned shares of collapsed outer
	// borders, which are established in this throwaway state while measuring the
	// principal table child.
	if box_node.is_table_wrapper() {
		for child in box_node.children() {
			if !child.display().is_table_inside() {
				continue
			}
			child_styled := child.as_node_with_style() or { continue }
			percentage_basis := if containing := box_state.containing_block_used_values() {
				containing.content_width()
			} else {
				CSSPixels.new(0)
			}
			_ = calculate_table_grid_intrinsic_widths(mut throwaway, child, percentage_basis)
			child_values := throwaway.try_get(child_styled) or { continue }
			if child_values.is_collapsed_borders_table_box() {
				greatest = greatest.plus(child_values.border_box_left()).plus(child_values.border_box_right())
			}
			break
		}
	}
	return clamp_to_max_dimension_value(greatest)
}

fn intrinsic_outer_width_contribution(mut state LayoutState, box &Box, constraint SizeConstraint) CSSPixels {
	node := unsafe { &Node(box) }
	styled := node.as_node_with_style() or { return CSSPixels.new(0) }
	mut values := state.get_mutable(styled)
	containing_width := if containing := values.containing_block_used_values() {
		containing.content_width()
	} else {
		CSSPixels.new(0)
	}
	resolve_box_model_edges(styled.computed_values(), mut values, containing_width.to_double())
	return intrinsic_outer_width_contribution_with_resolved_box_model(mut state, box, constraint, values, containing_width)
}

// FormattingContext::intrinsic_width_contribution() consumes box-model metrics
// already resolved by its formatting context. TableFormattingContext resolves
// all four cell edges once in compute_cell_measures(), then computes both the
// min- and max-content measures from that same state.
fn intrinsic_outer_width_contribution_with_resolved_box_model(mut state LayoutState, box &Box, constraint SizeConstraint, values &UsedValues, containing_width CSSPixels) CSSPixels {
	node := unsafe { &Node(box) }
	if inline_measurement_marker_is_external(node) { return CSSPixels.new(0) }
	styled := node.as_node_with_style() or { return CSSPixels.new(0) }
	preferred_width := definite_preferred_intrinsic_width(node, values, containing_width)
	mut inner := if width := preferred_width {
		report_definite_intrinsic_contribution()
		width
	} else if constraint == .min_content {
		calculate_min_content_width(mut state, box)
	} else {
		calculate_max_content_width(mut state, box)
	}
	// A cyclic inline percentage is automatic for intrinsic sizing, but an
	// independently definite block size can still transfer through the ratio.
	if preferred_width == none && box.has_preferred_aspect_ratio() {
		if containing := values.containing_block_used_values() {
			height := styled.computed_values().size_value(.height)
			if !height.contains_percentage() || containing.has_definite_height() {
				if resolved := resolve_layout_content_size(node,height,containing.content_height(),values,false) {
					inner = intrinsic_content_width_from_aspect_ratio(box,values,resolved)
				}
			}
		}
	}
	preferred := styled.computed_values().size_value(.width)
	// A cyclic percentage preferred size behaves as auto during intrinsic
	// sizing. It must not be resolved against an otherwise unrelated definite
	// ancestor merely because that ancestor was copied into the throwaway
	// state.
	if preferred_width == none {
		if preferred.is_min_content() {
			inner = css_pixels_max(inner, calculate_min_content_width(mut state, box))
		} else if preferred.is_max_content() {
			inner = css_pixels_max(inner, calculate_max_content_width(mut state, box))
		} else if preferred.is_fit_content() {
			inner = css_pixels_max(inner, calculate_fit_content_width(mut state, box, AvailableSize.make_definite(containing_width)))
		} else if !preferred.contains_percentage() && !preferred.is_stretch() {
			if resolved := resolve_layout_content_size(node, preferred, containing_width, values, true) {
				// A definite preferred width determines the box's content width in
				// the intrinsic-layout pass. Its descendants do not floor that width;
				// overflow is deliberately excluded from the parent's contribution.
				inner = resolved
			}
		}
	}
	available_width := if constraint == .min_content {
		AvailableSize.make_min_content()
	} else {
		AvailableSize.make_max_content()
	}
	if !should_treat_max_width_as_none(state, node, available_width) {
		max_width := styled.computed_values().size_value(.max_width)
		if max_width.is_min_content() {
			inner = css_pixels_min(inner, calculate_min_content_width(mut state, box))
		} else if max_width.is_max_content() {
			inner = css_pixels_min(inner, calculate_max_content_width(mut state, box))
		} else if max_width.is_fit_content() {
			inner = css_pixels_min(inner, calculate_fit_content_width(mut state, box, available_width))
		} else if maximum := resolve_layout_content_size(node, max_width, containing_width, values, true) {
			inner = css_pixels_min(inner, maximum)
		}
	}
	min_width := styled.computed_values().size_value(.min_width)
	if min_width.is_min_content() {
		inner = css_pixels_max(inner, calculate_min_content_width(mut state, box))
	} else if min_width.is_max_content() {
		inner = css_pixels_max(inner, calculate_max_content_width(mut state, box))
	} else if min_width.is_fit_content() {
		inner = css_pixels_max(inner, calculate_fit_content_width(mut state, box, available_width))
	} else if !min_width.is_stretch() {
		if minimum := resolve_layout_content_size(node, min_width, containing_width, values, true) {
			inner = css_pixels_max(inner, minimum)
		}
	}
	return inner.plus(flex_or_grid_item_outer_inline_edges(values))
}

fn flex_formatting_context_adjust_cross_size_through_aspect_ratio_for_main_size_min_max_constraints(mut state LayoutState, item &Node, item_state &UsedValues, cross_size CSSPixels, row_axis bool, available_main_size ?CSSPixels) CSSPixels {
	box := item.as_box() or { return cross_size }
	ratio := box.preferred_aspect_ratio() or { return cross_size }
	min_property := if row_axis { css.PropertyID.min_width } else { css.PropertyID.min_height }
	max_property := if row_axis { css.PropertyID.max_width } else { css.PropertyID.max_height }
	mut adjusted_cross_size := cross_size
	if maximum := flex_main_size_for_constraint(mut state, item, item.computed_values().size_value(max_property), item_state, row_axis, available_main_size) {
		transferred_maximum := if row_axis {
			maximum.divided_by_fraction(ratio)
		} else {
			maximum.times_fraction(ratio)
		}
		adjusted_cross_size = css_pixels_min(adjusted_cross_size, transferred_maximum)
	}
	if minimum := flex_main_size_for_constraint(mut state, item, item.computed_values().size_value(min_property), item_state, row_axis, available_main_size) {
		transferred_minimum := if row_axis {
			minimum.divided_by_fraction(ratio)
		} else {
			minimum.times_fraction(ratio)
		}
		adjusted_cross_size = css_pixels_max(adjusted_cross_size, transferred_minimum)
	}
	return adjusted_cross_size
}

fn flex_cross_width_behaves_as_auto(item &Node, item_state &UsedValues, constraint SizeConstraint) bool {
	preferred := item.computed_values().size_value(.width)
	if preferred.is_auto() || preferred.is_stretch() {
		return true
	}
	if preferred.contains_percentage() {
		return constraint == .max_content || !item.is_replaced_box()
	}
	box := item.as_box() or { return false }
	if box.has_preferred_aspect_ratio() && preferred.is_intrinsic_sizing_constraint() {
		auto_size := box.auto_content_box_size()
		return auto_size.height == none || item_state.has_definite_height()
	}
	return false
}

fn flex_cross_intrinsic_width_contribution(mut state LayoutState, item &Node, constraint SizeConstraint, resolve_percentage_min_max_sizes bool, percentage_basis CSSPixels, available_main_size ?CSSPixels) CSSPixels {
	box := item.as_box() or { return CSSPixels.new(0) }
	styled := item.as_node_with_style() or { return CSSPixels.new(0) }
	item_state := state.get(styled)
	cross_size_auto := flex_cross_width_behaves_as_auto(item, item_state, constraint)
	mut size := if cross_size_auto {
		if constraint == .min_content {
			calculate_min_content_width(mut state, box)
		} else {
			calculate_max_content_width(mut state, box)
		}
	} else {
		preferred := item.computed_values().size_value(.width)
		if preferred.is_min_content() {
			calculate_min_content_width(mut state, box)
		} else if preferred.is_max_content() {
			calculate_max_content_width(mut state, box)
		} else if preferred.is_fit_content() {
			calculate_fit_content_width(mut state, box, AvailableSize.make_definite(percentage_basis))
		} else {
			resolve_layout_content_size(item, preferred, percentage_basis, item_state, true) or {
				if constraint == .min_content {
					calculate_min_content_width(mut state, box)
				} else {
					calculate_max_content_width(mut state, box)
				}
			}
		}
	}
	if cross_size_auto && box.has_preferred_aspect_ratio() {
		size = flex_formatting_context_adjust_cross_size_through_aspect_ratio_for_main_size_min_max_constraints(mut state, item, item_state, size, false, available_main_size)
	}

	min_size := item.computed_values().size_value(.min_width)
	mut minimum := CSSPixels.new(0)
	if !min_size.is_auto()
		&& (resolve_percentage_min_max_sizes || !min_size.contains_percentage()) {
		minimum = flex_main_size_for_constraint(mut state, item, min_size, item_state, true, percentage_basis) or { CSSPixels.new(0) }
	}
	max_size := item.computed_values().size_value(.max_width)
	mut maximum := CSSPixels.max()
	available_cross_size := if constraint == .min_content {
		AvailableSize.make_min_content()
	} else {
		AvailableSize.make_max_content()
	}
	if !should_treat_max_width_as_none(state, item, available_cross_size)
		&& (resolve_percentage_min_max_sizes || !max_size.contains_percentage()) {
		maximum = flex_main_size_for_constraint(mut state, item, max_size, item_state, true, percentage_basis) or { CSSPixels.max() }
	}
	size = css_pixels_max(minimum, css_pixels_min(size, maximum))
	return size.plus(flex_or_grid_item_outer_inline_edges(item_state))
}

fn flex_formatting_context_calculate_cross_min_content_contribution(mut state LayoutState, item &Node, resolve_percentage_min_max_sizes bool, percentage_basis CSSPixels, available_main_size ?CSSPixels) CSSPixels {
	return flex_cross_intrinsic_width_contribution(mut state, item, .min_content, resolve_percentage_min_max_sizes, percentage_basis, available_main_size)
}

fn flex_formatting_context_calculate_cross_max_content_contribution(mut state LayoutState, item &Node, resolve_percentage_min_max_sizes bool, percentage_basis CSSPixels, available_main_size ?CSSPixels) CSSPixels {
	return flex_cross_intrinsic_width_contribution(mut state, item, .max_content, resolve_percentage_min_max_sizes, percentage_basis, available_main_size)
}

fn calculate_intrinsic_column_flex_width(mut state LayoutState, container &Node, items []&Node, constraint SizeConstraint) CSSPixels {
	mark_sized_by_ancestor_measurement(container, .column_flex_width)
	container_styled := container.as_node_with_style() or { return CSSPixels.new(0) }
	mut container_state := state.get_mutable(container_styled)
	// Intrinsic measurement marks this axis indefinite before entering the flex
	// algorithm. Do not reuse the numeric width retained in that state from an
	// earlier normal-layout pass as a percentage basis.
	initial_basis := if container_state.has_definite_width() {
		container_state.content_width()
	} else {
		CSSPixels.new(0)
	}
	available_main_size := if container_state.has_definite_height() {
		?CSSPixels(container_state.content_height())
	} else {
		?CSSPixels(none)
	}
	for item in items {
		styled := item.as_node_with_style() or { continue }
		mut item_state := state.get_mutable(styled)
		item_state.set_containing_block_used_values(container_state)
		resolve_box_model_edges(styled.computed_values(), mut item_state, initial_basis.to_double())
	}
	// A wrapped column's max-content cross size is the sum of the cross sizes
	// of the lines produced under the definite main size. Use the largest item
	// contribution as the available cross space while laying those lines out.
	if constraint == .max_content && flex_used_wrap(container.computed_values()) != .nowrap {
		mut largest := CSSPixels.new(0)
		for item in items {
			largest = css_pixels_max(largest, flex_formatting_context_calculate_cross_max_content_contribution(mut state, item, false, initial_basis, available_main_size))
		}
		if main_size := available_main_size {
			container_state.set_content_width(largest)
			result := run_wrapping_column_flex_formatting_context(mut state, container, mut container_state, items, largest, main_size, .intrinsic_sizing)
			return result.automatic_content_width
		}
		return largest
	}
	mut first_pass := CSSPixels.new(0)
	for item in items {
		contribution := if constraint == .min_content {
			flex_formatting_context_calculate_cross_min_content_contribution(mut state, item, false, initial_basis, available_main_size)
		} else {
			flex_formatting_context_calculate_cross_max_content_contribution(mut state, item, false, initial_basis, available_main_size)
		}
		first_pass = css_pixels_max(first_pass, contribution)
	}
	container_state.set_content_width(first_pass)
	// The first pass establishes the used intrinsic cross size; it does not
	// manufacture a definite percentage basis. Cyclic percentage minimums keep
	// resolving against the basis supplied to this intrinsic measurement.
	mut second_pass := CSSPixels.new(0)
	for item in items {
		contribution := if constraint == .min_content {
			flex_formatting_context_calculate_cross_min_content_contribution(mut state, item, true, initial_basis, available_main_size)
		} else {
			flex_formatting_context_calculate_cross_max_content_contribution(mut state, item, true, initial_basis, available_main_size)
		}
		second_pass = css_pixels_max(second_pass, contribution)
	}
	return second_pass
}

// CSS Flexbox intrinsic main/cross sizing. This is the main-axis algorithm
// used for row flex containers; column containers expose the largest cross
// contribution as their intrinsic width.
fn calculate_intrinsic_flex_width(mut state LayoutState, container &Node, constraint SizeConstraint) CSSPixels {
	mark_sized_by_ancestor_measurement(container, .flex_width)
	items := ordered_flex_items(container)
	if items.len == 0 {
		return CSSPixels.new(0)
	}
	if flex_physical_direction(container) in [.column, .column_reverse] {
		return calculate_intrinsic_column_flex_width(mut state, container, items, constraint)
	}
	container_style := container.computed_values()
	legacy_webkit_box := container_style.display().is_webkit_box_inside()
	wraps := !legacy_webkit_box && container_style.flex_wrap() != .nowrap
	if constraint == .min_content && wraps {
		mut largest := CSSPixels.new(0)
		for item in items {
			box := item.as_box() or { continue }
			largest = css_pixels_max(largest, intrinsic_outer_width_contribution(mut state, box, .min_content))
		}
		return largest
	}

	mut bases := []CSSPixels{}
	mut edges := []CSSPixels{}
	mut contributions := []CSSPixels{}
	mut desired_fractions := []f64{}
	mut sum_grow := 0.0
	mut sum_shrink := 0.0
	container_styled := container.as_node_with_style() or { return CSSPixels.new(0) }
	container_state := state.get(container_styled)
	for item in items {
		box := item.as_box() or { continue }
		styled := item.as_node_with_style() or { continue }
		mut item_state := state.get_mutable(styled)
		item_state.set_containing_block_used_values(container_state)
		resolve_box_model_edges(styled.computed_values(), mut item_state, 0)
		// A single-line flex container with a definite cross size gives stretched
		// items that definite cross size before their flex base is determined.
		// This lets a content flex basis transfer the size through an intrinsic
		// aspect ratio, exactly as the full FlexFormattingContext does in step 2.
		if !wraps
			&& container_state.has_definite_height()
			&& effective_flex_cross_alignment(container, item) in [.stretch, .normal]
			&& property_is_auto(item.computed_values(), .height)
			&& !property_is_auto(item.computed_values(), .margin_top)
			&& !property_is_auto(item.computed_values(), .margin_bottom) {
			inner_cross_size :=
				container_state.content_height().minus(item_state.margin_top).minus(item_state.margin_bottom).minus(item_state.padding_top).minus(item_state.padding_bottom).minus(item_state.border_top).minus(item_state.border_bottom)
			stretched_cross_size := clamp_layout_content_size(item, css_pixels_max(CSSPixels.new(0), inner_cross_size), container_state.content_height(), item_state, false)
			item_state.set_content_height(stretched_cross_size)
			item_state.set_has_definite_height(true)
		}
		edge := flex_or_grid_item_outer_inline_edges(item_state)
		basis_value := styled.computed_values().flex_basis()
		mut base := CSSPixels.new(0)
		preferred_width := styled.computed_values().size_value(.width)
		// used_flex_basis_for_item(): auto first retrieves width, and a
		// percentage flex basis becomes content when the intrinsically-sized
		// container has no definite main size.
		basis_depends_on_indefinite_container :=
			(!basis_value.is_content && basis_value.size.contains_percentage())
				|| (basis_value.size.is_auto() && preferred_width.contains_percentage())
		used_basis_is_content := basis_value.is_content
			|| (basis_value.size.is_auto() && preferred_width.is_auto())
			|| basis_depends_on_indefinite_container
		if used_basis_is_content {
			if transferred := flex_formatting_context_transferred_size_suggestion(item, item_state, true) {
				base = transferred
			} else {
				base = if constraint == .min_content
					&& flex_used_shrink_factor(styled.computed_values(), legacy_webkit_box) != 0 {
					calculate_min_content_width(mut state, box)
				} else {
					calculate_max_content_width(mut state, box)
				}
			}
		} else if !basis_value.is_content && !basis_value.size.is_auto() {
			// A definite flex basis is an inner size; box-sizing applies to it.
			base = resolve_layout_content_size(item, basis_value.size, CSSPixels.new(0),
				item_state, true) or { calculate_max_content_width(mut state, box) }
		} else if basis_value.size.is_auto() {
			base = resolve_layout_content_size(item, styled.computed_values().size_value(.width),
				CSSPixels.new(0), item_state, true) or { calculate_max_content_width(mut state, box) }
		} else {
			base = calculate_max_content_width(mut state, box)
		}
		contribution := intrinsic_outer_width_contribution(mut state, box, constraint)
		outer_base := base.plus(edge)
		mut difference := contribution.minus(outer_base)
		grow := f64(styled.computed_values().flex_grow())
		shrink := f64(flex_used_shrink_factor(styled.computed_values(), legacy_webkit_box))
		scaled_shrink := shrink * base.to_double()
		if difference.raw_value() > 0 {
			difference = if grow >= 1 {
				difference.divided_by_float(grow)
			} else {
				difference.scaled(grow)
			}
		} else if difference.raw_value() < 0 {
			difference = if scaled_shrink == 0 {
				CSSPixels.min()
			} else {
				difference.divided_by_float(scaled_shrink)
			}
		}
		bases << base
		edges << edge
		contributions << contribution
		desired_fractions << difference.to_double()
		sum_grow += grow
		sum_shrink += shrink
	}
	mut chosen := 0.0
	for fraction in desired_fractions {
		if fraction > chosen {
			chosen = fraction
		}
	}
	if chosen > 0 && sum_grow < 1 && sum_grow > 0 {
		chosen /= sum_grow
	} else if chosen < 0 && sum_shrink < 1 {
		chosen *= sum_shrink
	}
	mut total := CSSPixels.new(0)
	for index, item in items {
		if index >= bases.len {
			break
		}
		computed := item.computed_values()
		product := if chosen > 0 {
			chosen * f64(computed.flex_grow())
		} else if chosen < 0 {
			chosen * f64(flex_used_shrink_factor(computed, legacy_webkit_box)) * bases[index].to_double()
		} else {
			0.0
		}
		mut result := bases[index].plus(CSSPixels.nearest_value_for(product))
		styled := item.as_node_with_style() or { continue }
		item_state := state.get(styled)
		minimum := flex_used_main_minimum(mut state, item, item_state, true, none, false, legacy_webkit_box)
		maximum := flex_intrinsic_main_maximum(mut state, item, item_state, true, constraint)
		result = css_pixels_max(minimum, css_pixels_min(result, maximum))
		total = total.plus(result).plus(edges[index])
	}
	gap := resolve_layout_gap(container, .column_gap, total)
	if items.len > 1 {
		total = total.plus(gap.scaled(f64(items.len - 1)))
	}
	return clamp_to_max_dimension_value(total)
}

fn calculate_stretch_fit_width(box &Box, available_width AvailableSize) CSSPixels {
	if !available_width.is_definite() {
		return CSSPixels.new(0)
	}
	// calculate_fit_content_width() can be called after a tentative block-width
	// equation has put all over-constraint space into the end margin. LibWeb
	// resolves the authored box-model edges for the fit-content calculation;
	// that synthetic end margin must not reduce the stretch-fit size.
	mut measurement := UsedValues{}
	resolve_box_model_edges(box.computed_values(), mut measurement, available_width.to_px_or_zero().to_double())
	return available_width.to_px_or_zero().minus(measurement.margin_left).minus(measurement.margin_right).minus(measurement.padding_left).minus(measurement.padding_right).minus(measurement.border_left).minus(measurement.border_right)
}

fn calculate_fit_content_width(mut state LayoutState, box &Box, available_width AvailableSize) CSSPixels {
	if available_width.is_definite() {
		stretch := calculate_stretch_fit_width(box, available_width)
		maximum := calculate_max_content_width(mut state, box)
		if maximum.compare(stretch) <= 0 {
			return maximum
		}
		return css_pixels_max(calculate_min_content_width(mut state, box), stretch)
	}
	if available_width.is_min_content() {
		return calculate_min_content_width(mut state, box)
	}
	return calculate_max_content_width(mut state, box)
}

// CSS Sizing intrinsic block sizes. For block containers, tables and inline
// boxes the min-content block size is the max-content block size.
fn calculate_min_content_height(mut state LayoutState, box &Box, width CSSPixels) CSSPixels {
	mark_sized_by_ancestor_measurement(unsafe { &Node(box) }, .min_content_height)
	node := unsafe { &Node(box) }
	if (node.is_block_container() && node.computed_values().writing_mode() == .horizontal_tb) || node.display().is_table_inside() {
		return calculate_max_content_height(mut state, box, width)
	}
	if share_column_flex_intrinsic_heights && column_flex_shares_intrinsic_heights(node, box) {
		// With a definite width, the unwrapped physical column uses the same
		// unconstrained main size and the same intrinsic layout mode for both
		// requests. The max-content cache can answer either one.
		height := calculate_max_content_height(mut state, box, width)
		if verify_column_flex_intrinsic_heights {
			control := calculate_content_height_with_constraint(mut state, box, width, .min_content)
			eprintln('Vox column flex intrinsic height: width=${width.raw_value()} shared=${height.raw_value()} separate=${control.raw_value()}')
		}
		return height
	}
	if auto_size := box.auto_content_box_size().height {
		if ratio := box.auto_content_box_size().aspect_ratio {
			return width.divided_by_fraction(ratio)
		}
		return auto_size
	}
	if !node.has_children() {
		return CSSPixels.new(0)
	}
	mut mutable_box := unsafe { &Box(box) }
	mut cache := mutable_box.cached_intrinsic_sizes()
	key := width.raw_value()
	if cached := cache.cached_content_height(true, key) {
		return cached
	}
	// shared_intrinsic_heights.v: row flex and grid containers whose items
	// all have equal intrinsic block sizes.
	if flex_grid_shares_intrinsic_heights(node, box) {
		height := calculate_max_content_height(mut state, box, width)
		if verify_flex_grid_intrinsic_heights {
			control := calculate_content_height_with_constraint(mut state, box, width, .min_content)
			if control != height {
				eprintln('Vox flex/grid intrinsic height mismatch: ${layout_debug_tag(node)} display=${node.display().to_string()} width=${width.raw_value()} shared=${height.raw_value()} separate=${control.raw_value()}')
			}
		}
		return height
	}
	result := calculate_content_height_with_constraint(mut state, box, width, .min_content)
	cache = mutable_box.cached_intrinsic_sizes()
	cache.cache_content_height(true, key, result)
	return result
}

fn column_flex_shares_intrinsic_heights(node &Node, box &Box) bool {
	display := node.display()
	if !display.is_flex_inside() || display.is_webkit_box_inside() || node.is_replaced_box()
		|| node.is_fieldset_box() || node.is_svg_svg_box() || box.has_preferred_aspect_ratio() {
		return false
	}
	computed := node.computed_values()
	return computed.writing_mode() == .horizontal_tb && computed.flex_wrap() == .nowrap
		&& computed.effective_flex_direction() in [.column, .column_reverse]
}

fn calculate_max_content_height(mut state LayoutState, box &Box, width CSSPixels) CSSPixels {
	mark_sized_by_ancestor_measurement(unsafe { &Node(box) }, .max_content_height)
	if box.has_preferred_aspect_ratio() {
		if styled := unsafe { &Node(box) }.as_node_with_style() {
			box_state := state.get(styled)
			return intrinsic_content_height_from_aspect_ratio(box, box_state, width)
		}
	}
	if auto_height := box.auto_content_box_size().height {
		return auto_height
	}
	node := unsafe { &Node(box) }
	if styled := node.as_node_with_style() {
		box_state := state.get(styled)
		if max_content_height := max_content_size_for_replaced_element_without_natural_size(box,
			box.auto_content_box_size(), box_state, .height,
			ReplacedMaxContentSizeConstraints{}) {
			return max_content_height
		}
	}
	if !node.has_children() {
		return CSSPixels.new(0)
	}
	mut mutable_box := unsafe { &Box(box) }
	mut cache := mutable_box.cached_intrinsic_sizes()
	key := width.raw_value()
	if cached := cache.cached_content_height(false, key) {
		return cached
	}
	// automatic_height_answer.v: the inner layout that just ran at this width
	// without a height is this measurement.
	if answer := automatic_height_answer(mut state, box, width) {
		automatic_height_answer_counts[0]++
		if verify_automatic_height_answers {
			measured := calculate_content_height_with_constraint(mut state, box, width, .max_content)
			eprintln('VOX_AUTOMATIC_HEIGHT_ANSWERS answer display=${node.display().to_string()} equal=${measured == answer}')
			if measured != answer {
				automatic_height_answer_counts[2]++
				eprintln('VOX_AUTOMATIC_HEIGHT_ANSWERS mismatch tag=${layout_debug_tag(node)} display=${node.display().to_string()} width=${width.to_double()} answer=${answer.to_double()} measured=${measured.to_double()}')
			}
			cache = mutable_box.cached_intrinsic_sizes()
			cache.cache_content_height(false, key, measured)
			return measured
		}
		cache = mutable_box.cached_intrinsic_sizes()
		cache.cache_content_height(false, key, answer)
		return answer
	}
	automatic_height_answer_counts[1]++
	result := calculate_content_height_with_constraint(mut state, box, width, .max_content)
	cache = mutable_box.cached_intrinsic_sizes()
	cache.cache_content_height(false, key, result)
	return result
}

fn calculate_content_height_with_constraint(mut source_state LayoutState, box &Box, width CSSPixels, constraint SizeConstraint) CSSPixels {
	mark_sized_by_ancestor_measurement(unsafe { &Node(box) }, .content_height)
	node := unsafe { &Node(box) }
	styled := node.as_node_with_style() or { return CSSPixels.new(0) }
	mut throwaway := source_state.new_measurement_for_subtree(styled)
	defer { throwaway.release_measurement() }
	populate_intrinsic_containing_block_chain(mut throwaway, mut source_state, node)
	populate_intrinsic_external_containing_blocks(mut throwaway, mut source_state, node, node)
	mut values := throwaway.get_mutable(styled)
 if source := source_state.try_get(styled) {
  if basis := source.box_model_percentage_basis() { values.set_box_model_percentage_basis(basis) }
 }
 if containing := node.containing_block() {
  parent := throwaway.get_mutable(unsafe { &NodeWithStyle(containing) })
  values.set_containing_block_used_values(parent)
  resolve_box_model_edges(node.computed_values(),mut values,parent.content_width().to_double())
 }
	values.height_constraint = constraint
	values.set_indefinite_content_height()
	values.set_content_width(width)
	available_height := if constraint == .min_content {
		AvailableSize.make_min_content()
	} else {
		AvailableSize.make_max_content()
	}
	result := layout_inside_independent_formatting_context_with_mode(mut throwaway, node, mut values, .intrinsic_sizing, AvailableSpace.new(AvailableSize.make_definite(width), available_height))
	return clamp_to_max_dimension_value(result.automatic_content_height)
}

fn calculate_stretch_fit_height(box_state &UsedValues, available_height AvailableSize) CSSPixels {
	return available_height.to_px_or_zero().minus(box_state.margin_top).minus(box_state.margin_bottom).minus(box_state.padding_top).minus(box_state.padding_bottom).minus(box_state.border_top).minus(box_state.border_bottom)
}

fn calculate_fit_content_height(mut state LayoutState, box &Box, width CSSPixels, available_height AvailableSize) CSSPixels {
	if available_height.is_definite() {
		styled := unsafe { &Node(box) }.as_node_with_style() or { return CSSPixels.new(0) }
		box_state := state.get(styled)
		stretch := calculate_stretch_fit_height(box_state, available_height)
		maximum := calculate_max_content_height(mut state, box, width)
		if maximum.compare(stretch) <= 0 {
			return maximum
		}
		return css_pixels_max(calculate_min_content_height(mut state, box, width), stretch)
	}
	if available_height.is_min_content() {
		return calculate_min_content_height(mut state, box, width)
	}
	return calculate_max_content_height(mut state, box, width)
}

// Resolve the box's preferred block size to a used content-box size before
// inside layout. Unlike the legacy length-only helper, this handles intrinsic
// sizing keywords and the ratio-dependent auto axis.
// A height given as a calc-size() with a keyword basis resolves its calculation
// against the height that keyword gives the box.
fn resolve_content_height_for_node(mut state LayoutState, node &NodeWithStyle, used_values &UsedValues, containing_block_height ?f64) ?f64 {
	resolved := resolve_content_height_for_node_before_calc_size(mut state, node, used_values, containing_block_height) or {
		return none
	}
	computed := node.computed_values()
	size := computed.size_value(.height)
	if !size_has_keyword_calc_size(size) {
		return resolved
	}
	basis := if height := containing_block_height { ?CSSPixels(css_px(height)) } else { ?CSSPixels(none) }
	return resolve_calc_size_for_box(computed, used_values, size, false, css_px(resolved), basis).to_double()
}

fn resolve_content_height_for_node_before_calc_size(mut state LayoutState, node &NodeWithStyle, used_values &UsedValues, containing_block_height ?f64) ?f64 {
	computed := node.computed_values()
	size := computed.size_value(.height)
	box := unsafe { &Node(node) }.as_box() or {
		return resolve_definite_content_height(computed, containing_block_height)
	}
	if size.is_stretch() && containing_block_height != none && used_values.height_constraint == .none
		&& (!unsafe { &Node(node) }.is_flex_item() || flex_stretch_basis_is_definite(used_values, false)) {
		return stretch_fit_content_size(unsafe { &Node(node) }, used_values, css_px(containing_block_height), false).to_double()
	}
	if size.is_auto() || size.is_stretch() {
  if chromium_select_listbox(unsafe { &Node(node) }) {
   if height := box.auto_content_box_size().height { return height.to_double() }
  }
		if ratio := box.preferred_aspect_ratio() {
			if node.document().font_rendering_policy() == .chromium
				&& !unsafe { &Node(node) }.is_replaced_box() {
				return intrinsic_content_height_from_aspect_ratio(box, used_values,
					used_values.content_width()).to_double()
			}
			return used_values.content_width().divided_by_fraction(ratio).to_double()
		}
		return none
	}
	if size.contains_percentage() && containing_block_height == none {
		// An unresolved percentage block size is treated as auto.
		// BlockFormattingContext::resolve_used_height_if_treated_as_auto() then
		// transfers it from the inline size only for a box that
		// box_is_sized_as_replaced_element() selects; every other box takes its
		// automatic content height. A ratio alone is not enough: with both axes
		// automatic and no natural size the box is sized as an ordinary block.
		if ratio := box.preferred_aspect_ratio() {
			available_space := AvailableSpace.new(AvailableSize.make_definite(used_values.content_width()), AvailableSize.make_indefinite())
			if box_is_sized_as_replaced_element(state, unsafe { &Node(node) }, available_space) {
				if node.document().font_rendering_policy() == .chromium
					&& !unsafe { &Node(node) }.is_replaced_box() {
					return intrinsic_content_height_from_aspect_ratio(box, used_values,
						used_values.content_width()).to_double()
				}
				return used_values.content_width().divided_by_fraction(ratio).to_double()
			}
		}
		return none
	}
	if size.is_min_content() {
		return calculate_min_content_height(mut state, box, used_values.content_width()).to_double()
	}
	if size.is_max_content() {
		return calculate_max_content_height(mut state, box, used_values.content_width()).to_double()
	}
	if size.is_fit_content() {
		available_height := if height := containing_block_height {
			AvailableSize.make_definite(css_px(height))
		} else {
			AvailableSize.make_indefinite()
		}
		return calculate_fit_content_height(mut state, box, used_values.content_width(), available_height).to_double()
	}
	resolved := resolve_definite_content_height(computed, containing_block_height) or {
		return none
	}
	return content_height_for_box_sizing(computed, used_values, resolved)
}

fn clamp_content_height_for_node(mut state LayoutState, node &NodeWithStyle, used_values &UsedValues, value CSSPixels, containing_block_height ?f64) CSSPixels {
	block_edges :=
		used_values.border_top.plus(used_values.padding_top).plus(used_values.padding_bottom).plus(used_values.border_bottom)
	computed := node.computed_values()
	adjustment := if computed.box_sizing() == .border_box {
		block_edges.to_double()
	} else {
		0.0
	}
	// CSS 2 §10.7: apply max-height, then min-height, so a minimum wins over a
	// smaller maximum. This holds for intrinsic keywords as well, as in
	// `min-height: 44px; max-height: fit-content` on cybersport.ru's rows.
	mut result := value
	if maximum := content_height_limit_for_node(mut state, node, used_values, .max_height,
		adjustment, containing_block_height) {
		result = css_pixels_min(result, maximum)
	}
	if minimum := content_height_limit_for_node(mut state, node, used_values, .min_height,
		adjustment, containing_block_height) {
		result = css_pixels_max(result, minimum)
	}
	return result
}

// The content-box limit set by `min-height` or `max-height`, or none when the
// property does not constrain the height (auto, none, or an unresolvable
// percentage).
fn content_height_limit_for_node(mut state LayoutState, node &NodeWithStyle, used_values &UsedValues, property css.PropertyID, adjustment f64, containing_block_height ?f64) ?CSSPixels {
	computed := node.computed_values()
	size := computed.size_value(property)
	limit := content_height_limit_for_node_before_calc_size(mut state, node, used_values, size, property,
		adjustment, containing_block_height) or {
		// NB: Outside flex and grid layout, the automatic minimum size is zero,
		//     which a minimum given as a calc-size() with an auto basis resolves against.
		if property == .min_height && size.is_auto() && size.calc_size() != none {
			return resolve_calc_size_for_box(computed, used_values, size, false, CSSPixels.new(0),
				if height := containing_block_height { ?CSSPixels(css_px(height)) } else { ?CSSPixels(none) })
		}
		return none
	}
	if !size_has_keyword_calc_size(size) {
		return limit
	}
	return resolve_calc_size_for_box(computed, used_values, size, false, limit,
		if height := containing_block_height { ?CSSPixels(css_px(height)) } else { ?CSSPixels(none) })
}

fn content_height_limit_for_node_before_calc_size(mut state LayoutState, node &NodeWithStyle, used_values &UsedValues, size css.Size, property css.PropertyID, adjustment f64, containing_block_height ?f64) ?CSSPixels {
	computed := node.computed_values()
	if size.is_stretch() {
		if used_values.height_constraint != .none { return none }
		if unsafe { &Node(node) }.is_flex_item() && !flex_stretch_basis_is_definite(used_values, false) { return none }
		basis := containing_block_height or { return none }
		return stretch_fit_content_size(unsafe { &Node(node) }, used_values, css_px(basis), false)
	}
	if !(size.contains_percentage() && containing_block_height == none) {
		if specified := computed.length_percentage_to_px(property, containing_block_height or { 0 }) {
			return css_px(if specified > adjustment { specified - adjustment } else { 0.0 })
		}
	}
	if !size.is_min_content() && !size.is_max_content() && !size.is_fit_content() {
		return none
	}
	box := unsafe { &Node(node) }.as_box() or { return none }
	if size.is_min_content() {
		return calculate_min_content_height(mut state, box, used_values.content_width())
	}
	if size.is_max_content() {
		return calculate_max_content_height(mut state, box, used_values.content_width())
	}
	available_height := if height := containing_block_height {
		AvailableSize.make_definite(css_px(height))
	} else {
		AvailableSize.make_indefinite()
	}
	return calculate_fit_content_height(mut state, box, used_values.content_width(), available_height)
}

// The in-flow blocks that interrupt `container`'s inline formatting context.
// Atomic inlines and nested block containers establish their own contexts.
fn inline_flow_interrupting_blocks(container &Node) []&Node {
	mut blocks := []&Node{}
	collect_inline_flow_interrupting_blocks(container, mut blocks)
	return blocks
}

fn collect_inline_flow_interrupting_blocks(node &Node, mut blocks []&Node) {
	for child in node.children() {
		if is_inline_flow_interrupting_block(child) {
			blocks << child
			continue
		}
		if child.is_inline_node() && child.display().is_flow_inside() {
			collect_inline_flow_interrupting_blocks(child, mut blocks)
		}
	}
}

// Most horizontal subtrees have the same intrinsic width at every assigned
// height. Keep the height in the key when a cross-axis dependency can transfer
// it into width, including dependencies below an otherwise horizontal root.
fn intrinsic_width_inline_height_basis(state &LayoutState, box &Box, mut cache IntrinsicSizes) ?CSSPixels {
	node := unsafe { &Node(box) }
	values := state.try_get(node.as_node_with_style() or { return none }) or { return none }
	if !values.has_definite_height() {
		return none
	}
	if intrinsic_width_depends_on_height(node, mut cache) {
		return values.content_height()
	}
	return none
}

fn intrinsic_width_depends_on_height(root &Node, mut cache IntrinsicSizes) bool {
	if dependency := cache.width_depends_on_height_ {
		return dependency
	}
	mut depends_on_height := false
	mut pending := [root]
	for pending.len > 0 {
		node := pending.pop()
		if !node.is_text_node() {
			computed := node.computed_values()
			if computed.writing_mode() != .horizontal_tb
				|| (node.display().is_flex_inside()
					&& computed.flex_direction() in [.column, .column_reverse]
					&& flex_used_wrap(computed) != .nowrap) {
				depends_on_height = true
				break
			}
			if box := node.as_box() {
				if box.has_preferred_aspect_ratio()
					&& (computed.size_value(.height).contains_percentage()
						|| computed.size_value(.min_height).contains_percentage()
						|| computed.size_value(.max_height).contains_percentage()
						|| (computed.size_value(.height).is_auto()
							&& (node.is_flex_item() || node.is_grid_item()))) {
					depends_on_height = true
					break
				}
			}
		}
		for child in node.children() {
			pending << child
		}
	}
	// IntrinsicSizes is replaced by the same ancestor invalidation that clears
	// its measurements, so the subtree dependency cannot outlive those keys.
	cache.width_depends_on_height_ = depends_on_height
	return depends_on_height
}

fn intrinsic_width_repeat_adjustment(state &LayoutState,box &Box) CSSPixels {
 node := unsafe { &Node(box) }
 if !node.display().is_grid_inside() { return CSSPixels.new(0) }
 return grid_repeat_used_box_adjustment(state,node,true)
}
