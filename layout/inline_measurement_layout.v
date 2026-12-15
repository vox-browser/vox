@[has_globals]
module layout

import css
import dom
import os

const disable_inline_measurement_reuse = os.getenv('VOX_DISABLE_INLINE_MEASUREMENT_REUSE') != ''
const disable_inline_element_measurement_reuse = os.getenv('VOX_DISABLE_INLINE_ELEMENT_MEASUREMENT_REUSE') != ''
const inline_measurement_diagnostics = os.getenv('VOX_INLINE_MEASUREMENT_DIAGNOSTICS') != ''

const copy_inline_measurement_inputs = os.getenv('VOX_COPY_INLINE_MEASUREMENT_INPUTS') == '1'
const trace_inline_measurement_storage = os.getenv('VOX_TRACE_INLINE_MEASUREMENT_STORAGE') == '1'

__global inline_measurement_reuse_reported bool

struct InlineMeasurementKey {
	mode LayoutMode
	width_only bool
	space AvailableSpace
	width CSSPixels
	height CSSPixels
	definite_width bool
	definite_height bool
	width_constraint SizeConstraint
	height_constraint SizeConstraint
}

// Only the measurement pool owns these entries. The producer's UsedValues and
// scratch arena can retire before a sibling probe asks the same question.
@[heap]
struct InlineMeasurementLayout {
	key InlineMeasurementKey
	inputs []RetainedInlineInput
	font_generation u64
	font_policy dom.FontRenderingPolicy
	style_environment u64
	initial_height CSSPixels
	lines []LineBox
	inline_end ?StaticPositionRect
	// Resolved box-model edges and offsets of the root's inline boxes.
	values []RetainedInlineValues
	result InlineFormattingResult
}

fn inline_measurement_key(used &UsedValues, mode LayoutMode, space AvailableSpace,
	width_only bool) InlineMeasurementKey {
	definite_height := used.has_definite_height()
	return InlineMeasurementKey{
		mode: mode
		width_only: width_only
		space: space
		width: used.content_width()
		height: if !retain_inline_measurement_indefinite_height && !definite_height {
			CSSPixels.from_raw(0)
		} else { used.content_height() }
		definite_width: used.has_definite_width()
		definite_height: definite_height
		width_constraint: used.width_constraint
		height_constraint: used.height_constraint
	}
}

const repeat_inline_width_walks = os.getenv('VOX_REPEAT_INLINE_WIDTH_WALKS') == '1'
const trace_inline_width_walks = os.getenv('VOX_TRACE_INLINE_WIDTH_WALKS') == '1'

fn intrinsic_width_workspace_is_closed(root &Node) bool {
	if repeat_inline_width_walks {
		return inline_layout_workspace_is_closed(root, true) && intrinsic_inline_width_is_independent(root)
	}
	return check_inline_workspace(root, true, true)
}

fn inline_measurement_root_is_closed(root &Node, context ?&BlockFormattingContext) bool {
	return inline_measurement_root_is_closed_with_policy(root, context, false)
}

fn inline_measurement_root_is_closed_with_policy(root &Node,
	context ?&BlockFormattingContext, extended_roots bool) bool {
	return inline_measurement_is_eligible(root, context, extended_roots, false)
}

fn inline_measurement_is_eligible(root &Node, context ?&BlockFormattingContext,
	extended_roots bool, workspace_checked bool) bool {
	// First-line shaping retains a separate pseudo style. Until that style is
	// part of the reusable input signature, compute these lines afresh.
	if dom_node := root.dom_node() {
		if element := dom_node.as_element() {
			if css.computed_properties_for_pseudo_element(element, .first_line) != none { return false }
		}
	}
	if trace_inline_width_walks && workspace_checked {
		eprintln('VOX_INLINE_WIDTH_WALK reused=true')
	}
	closed := if workspace_checked {
		true
	} else if extended_roots && !disable_extended_inline_measurement_roots {
		measurement_inline_workspace_is_closed(root)
	} else { inline_layout_workspace_is_closed(root, true) }
	if root.child_count() == 0 || !closed {
		return false
	}
	// A closed workspace holds only text and inline boxes. A cached answer
	// restores the inline boxes' used values with the lines, so links, code
	// spans and emphasis no longer force a nested probe to lay the same lines
	// out again at every ancestor flex or grid level.
	if disable_inline_element_measurement_reuse {
		for child in root.children() {
			if !child.is_text_node() { return false }
		}
	}
	if bfc := context {
		if bfc.floating_boxes.len != 0 || bfc.has_line_clamp()
			|| bfc.laying_out_invisible_clamped_content
			|| (!bfc.margin_state.has_block_container_waiting_for_final_y_position()
				&& bfc.margin_state.current_collapsed_margin() != 0) {
			return false
		}
	}
	return true
}

fn inline_measurement_inputs_are_current(inputs []RetainedInlineInput) bool {
	// A dirty bit remains set throughout this pass. Compare the actual inputs
	// rather than treating that bit as a mutation between two intrinsic probes.
	for index, input in inputs {
		// Detached text has no inherited style. Reject changed membership before
		// asking the old node for computed_values().
		if index > 0 {
			parent := input.node.parent() or { return false }
			if u64(voidptr(parent)) != input.parent_id
				|| input.node.index_in_parent_ != input.sibling_index {
				return false
			}
		}
		computed := input.node.computed_values()
		if voidptr(computed) != voidptr(input.style)
			|| computed.mutation_revision() != input.style_revision
			|| !measurement_style_has_reusable_animation(computed)
			|| input.node.child_count() != input.child_count {
			return false
		}
		if text := input.node.as_text_node() {
			if text.text_for_rendering() != input.text
				|| !retained_text_font_owner_is_current(text) { return false }
		}
	}
	return true
}

fn run_inline_formatting_context_for_width(mut state LayoutState, containing_block &BlockContainer,
	mut used UsedValues, mode LayoutMode, space AvailableSpace,
	context ?&BlockFormattingContext, width_only bool) InlineFormattingResult {
	return run_inline_measurement(mut state, containing_block, mut used, mode, space, context,
		width_only, false)
}

fn run_inline_measurement(mut state LayoutState, containing_block &BlockContainer,
	mut used UsedValues, mode LayoutMode, space AvailableSpace,
	context ?&BlockFormattingContext, width_only bool, workspace_checked bool) InlineFormattingResult {
	root := unsafe { &Node(containing_block) }
	mut pool := state.measurement_chunk_pool_
	committed := state.subtree_root == none
	if disable_inline_measurement_reuse
		|| (committed && (disable_committed_inline_measurement_reuse || mode != .normal
			|| width_only || !space.width.is_definite()))
		|| pool == unsafe { nil } || pool.closed
		|| !inline_measurement_is_eligible(root, context, !committed, workspace_checked) {
		return run_uncached_inline_formatting_context_for_width(mut state, containing_block,
			mut used, mode, space, context, width_only)
	}
	key := closed_inline_measurement_key(used, mode, space, width_only)
	node_key := u64(voidptr(root))
	font_generation := css.css_style_computer_for(root.document()).font_computer().environment_generation()
	if !committed {
		if result := previous_inline_measurement(mut state, containing_block, mut used,
			context, pool, key, node_key, font_generation) {
			return result
		}
	}
	mut previous := pool.inline_measurements_[node_key] or { []&InlineMeasurementLayout{} }
	for cache_index, cached in previous {
		if cached.key == key && cached.font_generation == font_generation
			&& cached.font_policy == root.document().font_rendering_policy()
			&& cached.style_environment == root.document().style_environment_version()
			&& inline_measurement_inputs_are_current(cached.inputs) {
			if !key.definite_height && cached.initial_height != used.content_height() {
				report_indefinite_inline_measurement_height(root)
			}
			styled := unsafe { &NodeWithStyle(containing_block) }
			publish := committed && pool.measurement_cache_arena_ != unsafe { nil }
			if publish {
				used.publish_measurement_lines(state, styled, cached.lines)
			} else {
				used.borrow_retained_line_boxes(cached.lines)
			}
			if !width_only {
				if position := cached.inline_end { used.set_inline_end_static_position_rect(position) }
			}
			if cached.values.len > 0 {
				containing_values := state.get(styled)
				for index in 0 .. cached.values.len {
					entry := unsafe { &cached.values[index] }
					state.restore_measurement_values(entry.node, &entry.values, containing_values,
						publish)
				}
			}
			if mut bfc := context {
				delta := bfc.commit_pending_margin_before_inline_content()
				assert delta.raw_value() == 0
			}
			if inline_measurement_diagnostics && !inline_measurement_reuse_reported {
				inline_measurement_reuse_reported = true
				eprintln('Vox inline measurement: reused closed inline layout within pass')
			}
			if committed { report_committed_inline_measurement_reuse() }
			report_extended_inline_measurement(root)
			pool.note_measurement(root, true, true)
			if !committed { retain_recent_measurement(mut previous, cache_index, root) }
			return cached.result
		}
	}
	// Final layout may consume an already retained measurement, but never
	// populates the disposable measurement cache or changes its eviction order.
	if committed || !pool.allows_measurement_recording(root, true) {
		return run_uncached_inline_formatting_context_for_width(mut state, containing_block,
			mut used, mode, space, context, width_only)
	}
	result := run_uncached_inline_formatting_context_for_width(mut state, containing_block,
		mut used, mode, space, context, width_only)
	// Discarded whitespace never starts inline content and must not consume a
	// pending block margin on replay. Only retain results which produced text.
	if used.line_boxes.len == 0 || !used.line_boxes.any(it.fragments_.len > 0) {
		return result
	}
	// The ordinary text shaping caches retain their own payloads. Copy line
	// fragments and glyph runs explicitly; none may point into this probe's arena.
	mut retained := pool.enter_measurement_cache()
	defer { retained.finish() }
	mut inputs := []RetainedInlineInput{}
	if !collect_inline_inputs_with_measurement_roots(root, true,
		!disable_extended_inline_measurement_roots, mut inputs)
		|| !retained_inline_text_fonts_are_current(inputs) { return result }
	owned_inputs := own_inline_measurement_inputs(mut inputs)
	mut values := []RetainedInlineValues{cap: if copy_inline_measurement_inputs {
		0
	} else {
		retained_styled_descendant_count(owned_inputs)
	}}
	for index, input in owned_inputs {
		if index == 0 { continue }
		styled := input.node.as_node_with_style() or { continue }
		if snapshot := state.try_get(styled) {
			values << RetainedInlineValues{node: styled, values: *snapshot}
			mut owned := unsafe { &values[values.len - 1].values }
			own_measurement_snapshot(mut owned, snapshot)
		}
	}
	if trace_inline_measurement_storage {
		eprintln('Vox inline measurement storage: count=${owned_inputs.len} bytes=${owned_inputs.len * int(sizeof(RetainedInlineInput))} snapshots=${values.len} capacity=${values.cap}')
	}
	cached := &InlineMeasurementLayout{
		key: key
		inputs: owned_inputs
		font_generation: css.css_style_computer_for(root.document()).font_computer().environment_generation()
		font_policy: root.document().font_rendering_policy()
		style_environment: root.document().style_environment_version()
		initial_height: used.content_height()
		lines: clone_inline_layout_lines(used.line_boxes, false)
		inline_end: used.inline_end_static_position_rect()
		values: values
		result: result
	}
	mut entries := pool.inline_measurements_[node_key] or { []&InlineMeasurementLayout{} }
	if entries.len == 4 { entries.delete(0) }
	entries << cached
	pool.inline_measurements_[node_key] = entries
	pool.note_measurement(root, true, false)
	return result
}

// The private collector already runs in the measurement cache arena. Transfer
// its vector after detaching borrowed rendering strings from the text nodes.
fn own_inline_measurement_inputs(mut inputs []RetainedInlineInput) []RetainedInlineInput {
	if copy_inline_measurement_inputs {
		mut owned := []RetainedInlineInput{cap: inputs.len}
		for input in inputs {
			owned << RetainedInlineInput{ ...input, text: input.text.clone() }
		}
		return owned
	}
	for i in 0 .. inputs.len {
		if inputs[i].text.len > 0 {
			inputs[i] = RetainedInlineInput{ ...inputs[i], text: inputs[i].text.clone() }
		}
	}
	return inputs
}
