@[has_globals]
module layout

import css
import dom
import os
import platform

// Same-binary control: generated content keeps every inline context it is in
// on the uncached path.
const disable_generated_inline_reuse = os.getenv('VOX_DISABLE_GENERATED_INLINE_REUSE') != ''
// Same-binary control: list-item, marker and table-cell roots lay their
// committed lines out on the uncached path.
const disable_committed_list_and_cell_inline_reuse = os.getenv('VOX_DISABLE_COMMITTED_LIST_AND_CELL_INLINE_REUSE') != ''

struct RetainedInlineInput {
	node           &Node
	style          &css.ComputedValues
	style_revision u64
	child_count    int
	parent_id      u64
	sibling_index  int
	text           string
	font_list      ?&css.FontCascadeList
	font_generation u64
	line_height    CSSPixels
	root_font_size f64
	root_line_height f64
	image          ?&RetainedBlockImageInput
	measurement_image ?&MeasurementImageInput
	simple_svg     ?&RetainedSimpleSVGInput
}

struct RetainedInlineValues {
	node   &NodeWithStyle
	values UsedValues
}

fn append_retained_inline_snapshot(mut snapshots []RetainedInlineValues,
	node &NodeWithStyle, values &UsedValues) {
	// Write into the final vector slot. A by-value UsedValues local is boxed
	// by current V even though it is immediately copied into this record.
	snapshots << RetainedInlineValues{ node: node, values: *values }
	mut snapshot := unsafe { &snapshots[snapshots.len - 1].values }
	snapshot.containing_block_used_values_ = none
	if rare := snapshot.rare_ { snapshot.rare_ = rare.clone() }
}

// Text nodes are validated as inputs and have no UsedValues records.
fn retained_styled_descendant_count(inputs []RetainedInlineInput) int {
	mut count := 0
	for index in 1 .. inputs.len {
		if inputs[index].node.has_style_ {
			count++
		}
	}
	return count
}

@[heap]
struct RetainedInlineLayout {
	inputs            []RetainedInlineInput
	values            []RetainedInlineValues
	space             AvailableSpace
	font_generation   u64
	font_policy       dom.FontRenderingPolicy
	style_environment u64
	content_width     CSSPixels
	lines             []LineBox
	inline_end        StaticPositionRect
	result            InlineFormattingResult
	same_pass_key     InlineMeasurementKey
mut:
	paint_lines_  []TextLine
	paint_origin_ css.CSSPixelPoint
	paint_ready_  bool
	visual_lines_ map[u64][]dom.VisualLine
}

// Reusing line layout requires a closed inline context: no floats, atomic
// children, shifted positioned content, first-letter splits or clamp effects.
// Other contexts continue through the ordinary formatting algorithm.
// Whether the inline formatting context rooted at `box` can keep retained
// lines between and within passes (tests and diagnostics).
pub fn inline_context_inputs_are_retainable(box &Node) bool {
	mut inputs := []RetainedInlineInput{}
	return collect_committed_inline_inputs(box, mut inputs)
}

// The inputs of a committed inline context. A list item or table cell lays
// its principal lines out like a paragraph, as measurements already treat it
// (measurement_inline_roots.v): an outside marker has its own formatting run,
// whose one text child is revalidated like any text, and the table algorithm
// sizes and aligns the cell around its lines.
fn collect_committed_inline_inputs(root &Node, mut inputs []RetainedInlineInput) bool {
	extended := !disable_committed_list_and_cell_inline_reuse
		&& !disable_extended_inline_measurement_roots
		&& (root.is_list_item_box() || root.display().is_table_cell()
		|| root.is_list_item_marker_box())
		&& measurement_inline_workspace_is_closed(root)
	return collect_inline_inputs_with_measurement_roots(root, true, extended, mut inputs)
}

fn collect_retained_inline_inputs(node &Node, root bool, mut inputs []RetainedInlineInput) bool {
	return collect_inline_inputs_with_measurement_roots(node, root, false, mut inputs)
}

fn collect_inline_inputs_with_measurement_roots(node &Node, root bool,
	extended_roots bool, mut inputs []RetainedInlineInput) bool {
	marker_root := extended_roots && root && node.is_list_item_marker_box()
		&& !disable_marker_inline_measurement_reuse
	return collect_inline_inputs_with_measurement_policy(node, root, extended_roots,
		marker_root, mut inputs)
}

fn collect_inline_inputs_with_measurement_policy(node &Node, root bool,
	extended_roots bool, marker_root bool, mut inputs []RetainedInlineInput) bool {
	if root {
		if dom_node := node.dom_node() {
			if element := dom_node.as_element() {
				// The snapshot currently records ordinary element styles only.
				if css.computed_properties_for_pseudo_element(element, .first_line) != none { return false }
			}
		}
	}
	if extended_roots && !root && inline_measurement_marker_is_external(node) { return true }
	if marker_root && !root && !node.is_text_node() { return false }
	computed := node.computed_values()
	// Generated boxes and text from authored strings are validated like any
	// other input: their text, style and place. Counters, quotes, attributes
	// and images come from state outside the context.
	generated := node.is_generated_for_pseudo_element() || node.is_generated_text_node()
	if (generated && !marker_root && (disable_generated_inline_reuse
		|| generated_content_uses_document_state(node)))
		|| node.is_in_ua_internal_shadow_tree() || node.is_svg_box() || node.is_replaced_box()
		|| node.is_floating() || !retained_layout_position_is_unshifted(node)
		|| (node.is_list_item_box() && !(root && extended_roots))
		|| (node.is_list_item_marker_box() && !(root && marker_root)) {
		return false
	}
	if !root && !node.is_text_node() && (!node.is_inline_node() || node.is_break_node()) {
		return false
	}
	if root && ((!node.display().is_flow_inside() && !(extended_roots && node.display().is_table_cell()))
		|| node.computed_values().writing_mode() != .horizontal_tb) {
		return false
	}
	if computed.has_animated_properties() || computed.mutation_revision() == 0 {
		return false
	}
	if metrics := node.as_node_with_style_and_box_model_metrics() {
		if metrics.continuation_of_node() != none { return false }
	}
	mut text := ''
	if value := node.as_text_node() {
		if value.first_letter_ != none || value.source_range_length_ != none
			|| value.is_empty_editable_ || value.produces_line_box_fragment_when_empty_ {
			return false
		}
		// A fresh rendering string is a cache on the text node. Keep it in
		// the native document when the input vector uses temporary storage.
		mut retained := if !value.text_for_rendering_valid_ {
			retain_geometry_allocations()
		} else {
			platform.RetainedAllocationScope{}
		}
		text = value.text_for_rendering()
		retained.finish()
	}
	line_height := computed.line_height()
	inputs << RetainedInlineInput{
		node:           node
		style:          computed
		style_revision: computed.mutation_revision()
		child_count:    node.child_count()
		parent_id:      if root {
			u64(0)
		} else if parent := node.parent() {
			u64(voidptr(parent))
		} else {
			0
		}
		sibling_index:  node.index_in_parent_
		text:           text
		font_list:      computed.cached_computed_font_list()
		font_generation: computed.cached_computed_font_list_generation_
		line_height:    line_height
		root_font_size: computed.root_font_size_px_
		root_line_height: computed.root_line_height_px_
	}
	for child in node.children() {
		if !collect_inline_inputs_with_measurement_policy(child, false, extended_roots,
			marker_root, mut inputs) { return false }
	}
	return true
}

fn retained_inline_text_fonts_are_current(inputs []RetainedInlineInput) bool {
	for input in inputs {
		if text := input.node.as_text_node() {
			if !retained_text_font_owner_is_current(text) { return false }
		}
	}
	return true
}

const repeat_retained_style_reads = os.getenv('VOX_REPEAT_RETAINED_STYLE_READS') == '1'
const trace_retained_style_reads = os.getenv('VOX_TRACE_RETAINED_STYLE_READS') == '1'
__global retained_style_read_checks u64

fn retained_inline_inputs_are_current(inputs []RetainedInlineInput) bool {
	for index, input in inputs {
		// A replacement can preserve the parent's child count while detaching
		// the old text node. Its inherited style is no longer accessible.
		if index > 0 {
			parent := input.node.parent() or { return false }
			if u64(voidptr(parent)) != input.parent_id
				|| input.node.index_in_parent_ != input.sibling_index {
				return false
			}
		}
		if svg_input := input.simple_svg {
			owner := input.node.dom_node() or { return false }
			if svg_input.elements.len == 0 || voidptr(owner) != voidptr(svg_input.elements[0].element.as_node()) { return false }
			if !retained_simple_svg_input_is_current(svg_input) { return false }
		}
		if previous := input.image {
			current := retained_block_image_input(input.node) or { return false }
			if current != *previous { return false }
		}
		if input.node.needs_layout_update()
			|| voidptr(input.node.computed_values()) != voidptr(input.style) {
			return false
		}
		// Membership and style identity are current. No callback intervenes
		// before the revision and animation checks.
		if repeat_retained_style_reads {
			if input.node.computed_values().mutation_revision() != input.style_revision
				|| input.node.computed_values().has_animated_properties() { return false }
		} else {
			if trace_retained_style_reads {
				retained_style_read_checks++
				if retained_style_read_checks % 1024 == 1 {
					eprintln('VOX_RETAINED_STYLE_READS checked=${retained_style_read_checks}')
				}
			}
			if input.style.mutation_revision() != input.style_revision
				|| input.style.has_animated_properties() { return false }
		}
		if input.node.child_count() != input.child_count { return false }
		if text := input.node.as_text_node() {
			if text.text_for_rendering() != input.text
				|| !retained_text_font_owner_is_current(text) { return false }
		}
	}
	return true
}

// A completed face advances the document font generation even for other
// weights and families. After ordinary style/tree validation, retain geometry
// when its actual faces and metric contexts match. Pending cascades additionally
// require the original live FontComputer cache entry, which expires on selected
// face loads, failures, display-period changes and descriptor mutations.
fn retained_layout_fonts_are_current(inputs []RetainedInlineInput) bool {
	mut reused_pending := false
	for input in inputs {
		previous := input.font_list or { return false }
		computed := input.node.computed_values()
		computer := css.css_style_computer_for(input.node.document()).font_computer()
		current := computed.computed_font_list(computer)
		same_pending := retained_pending_layout_cascade_is_current(input, previous, current, computed, computer)
		if (!same_pending && !previous.equals(current)) || computed.line_height() != input.line_height
			|| computed.root_font_size_px_ != input.root_font_size
			|| computed.root_line_height_px_ != input.root_line_height {
			return false
		}
		reused_pending = reused_pending || same_pending
	}
	if reused_pending { report_live_pending_layout_reuse() }
	return true
}

fn copy_retained_inline_lines(lines []LineBox) []LineBox {
	mut result := []LineBox{cap: lines.len}
	for index in 0 .. lines.len {
		line := unsafe { &lines[index] }
		// Appending a local record makes V derive a second deep clone of its
		// arrays. A literal preserves exactly these two explicit buffer copies.
		result << LineBox{
			...line
			fragments_:               line.fragments_.clone()
			static_position_markers_: line.static_position_markers_.clone()
		}
	}
	return result
}

// Cache-owned buffers are immutable. A public mutable UsedValues handle must
// detach both the line headers and their mutable fragments before exposing them.
fn (mut used UsedValues) borrow_retained_line_boxes(lines []LineBox) {
	unsafe { used.line_boxes = lines }
	used.line_boxes_are_shared_ = lines.len > 0
}

fn (mut used UsedValues) ensure_mutable_line_boxes() {
	if !used.line_boxes_are_shared_ { return }
	mut retained := retain_geometry_allocations()
	defer { retained.finish() }
	used.line_boxes = copy_retained_inline_lines(used.line_boxes)
	used.line_boxes_are_shared_ = false
}

fn (mut used UsedValues) clear_line_boxes() {
	if used.line_boxes_are_shared_ {
		used.line_boxes = []LineBox{}
		used.line_boxes_are_shared_ = false
	} else {
		used.line_boxes.clear()
	}
}

fn run_inline_formatting_context_internal(mut state LayoutState, containing_block &BlockContainer,
	mut used UsedValues, mode LayoutMode, space AvailableSpace,
	context ?&BlockFormattingContext) InlineFormattingResult {
	// Lines and glyph runs are published by this operation. Keep their entire
	// construction durable while the surrounding block/flex workspace retires.
	mut retained := retain_geometry_allocations()
	defer { retained.finish() }
	root := unsafe { &Node(containing_block) }
	mut eligible := mode == .normal && state.subtree_root == none && space.width.is_definite()
	if incremental_layout_diagnostics {
		note_inline_layout_outcome(if mode != .normal {
			0
		} else if state.subtree_root != none {
			1
		} else if !space.width.is_definite() {
			2
		} else {
			-1
		})
	}
	if bfc := context {
		eligible = eligible && bfc.floating_boxes.len == 0 && !bfc.has_line_clamp()
			&& !bfc.laying_out_invisible_clamped_content
			&& (bfc.margin_state.has_block_container_waiting_for_final_y_position()
				|| bfc.margin_state.current_collapsed_margin() == 0)
	}
	if !eligible {
		if incremental_layout_diagnostics && mode == .normal && state.subtree_root == none
			&& space.width.is_definite() {
			note_inline_layout_outcome(3)
		}
		return run_uncached_inline_formatting_context(mut state, containing_block, mut used, mode,
			space, context)
	}
	font_generation :=
		css.css_style_computer_for(root.document()).font_computer().environment_generation()
	key := u64(voidptr(root))
	same_pass_key := exact_inline_layout_key(used, mode, space)
	if !disable_same_pass_inline_reuse {
		if cached := state.inline_layouts_[key] {
			if cached.same_pass_key == same_pass_key
				&& cached.font_generation == font_generation
				&& cached.font_policy == root.document().font_rendering_policy()
				&& cached.style_environment == root.document().style_environment_version()
				&& same_pass_inline_inputs_are_current(cached.inputs) {
				report_same_pass_inline_reuse()
				if incremental_layout_diagnostics { note_inline_layout_outcome(4) }
				return restore_retained_inline_layout(mut state, containing_block, mut used,
					context, key, cached)
			}
		}
	}
	mut backoff := state.block_layout_backoff_
	backoff_key := if backoff != unsafe { nil } { retained_inline_backoff_key(root) } else { none }
	if cached := state.previous_inline_layouts_[key] {
		if cached.space == space
			&& cached.font_policy == root.document().font_rendering_policy()
			&& cached.style_environment == root.document().style_environment_version()
			&& cached.content_width == used.content_width()
			&& retained_inline_inputs_are_current(cached.inputs)
			&& (cached.font_generation == font_generation
				|| retained_layout_fonts_are_current(cached.inputs)) {
			report_relative_flow_layout_reuse(cached.inputs)
			if cached.font_generation != font_generation && retained_font_generation_diagnostics {
				eprintln('Vox retained inline font generation: ${cached.font_generation} -> ${font_generation}, ${cached.inputs.len} inputs')
			}
			if incremental_layout_diagnostics { note_inline_layout_outcome(5) }
			return restore_retained_inline_layout(mut state, containing_block, mut used,
				context, key, cached)
		}
		if incremental_layout_diagnostics {
			note_inline_layout_outcome(if cached.space != space || cached.content_width != used.content_width() {
				6
			} else if !retained_inline_inputs_are_current(cached.inputs) {
				7
			} else {
				8
			})
		}
	} else if incremental_layout_diagnostics {
		note_inline_layout_outcome(if state.previous_inline_layouts_.len == 0 { 9 } else { 10 })
	}
	// Contexts whose inputs keep being rejected skip collecting them for a
	// growing number of passes (retained_block_layout.v); a reusable snapshot
	// is cheaper than laying the lines out again, so misses do not back off.
	mut collect := true
	if collecting_key := backoff_key { collect = backoff.allows_collecting(collecting_key) }
	mut workspace := if collect && cache_uses_entered_document_storage(root.document()) {
		begin_nested_geometry_scratch(root.document(), mode)
	} else {
		DocumentGeometryScope{}
	}
	defer { workspace.finish() }
	mut inputs := []RetainedInlineInput{}
	collected := collect && collect_committed_inline_inputs(root, mut inputs)
	// Only successful snapshots keep the finished input vector. Growth and
	// partial walks can retire with the probe before laying out the lines.
	workspace.scratch.leave()
	if !collected {
		workspace.finish()
		if incremental_layout_diagnostics { note_inline_layout_outcome(if collect { 11 } else { 12 }) }
		if collect {
			if rejected_key := backoff_key { backoff.escalate(rejected_key) }
		}
		if inline_layout_workspace_is_closed(root, true) {
			return run_closed_inline_layout(mut state, containing_block, mut used, mode,
				space, context)
		}
		return run_uncached_inline_formatting_context(mut state, containing_block, mut used, mode,
			space, context)
	}
	result := run_closed_inline_layout(mut state, containing_block, mut used, mode,
		space, context)
	if !retained_inline_text_fonts_are_current(inputs) { return result }
	if used.line_boxes.len == 0 || !used.line_boxes.any(it.fragments_.len > 0) { return result }
	mut snapshots := []RetainedInlineValues{cap: retained_styled_descendant_count(inputs)}
	for input in inputs[1..] {
		styled := input.node.as_node_with_style() or { continue }
		if values := state.try_get(styled) {
			append_retained_inline_snapshot(mut snapshots, styled, values)
		}
	}
	if accepted_key := backoff_key { backoff.note_reuse(accepted_key) }
	state.inline_layouts_[key] = &RetainedInlineLayout{
		inputs:            if workspace.active { inputs[..inputs.len].clone() } else { inputs }
		values:            snapshots
		space:             space
		font_generation:   font_generation
		font_policy:       root.document().font_rendering_policy()
		style_environment: root.document().style_environment_version()
		content_width:     used.content_width()
		lines:             copy_retained_inline_lines(used.line_boxes)
		inline_end:        used.inline_end_static_position_rect() or { StaticPositionRect{} }
		result:            result
		same_pass_key:     same_pass_key
	}
	return result
}

// VOX_INCREMENTAL_LAYOUT_DIAGNOSTICS: how each inline formatting context of
// the process was answered.
__global inline_layout_outcome_counts [13]u64

fn note_inline_layout_outcome(outcome int) {
	if outcome >= 0 { inline_layout_outcome_counts[outcome]++ }
}

fn report_inline_layout_outcomes() {
	if !incremental_layout_diagnostics { return }
	c := inline_layout_outcome_counts
	eprintln('VOX_INLINE_LAYOUT intrinsic=${c[0]} measurement=${c[1]} indefinite=${c[2]} ineligible=${c[3]} same_pass=${c[4]} restored=${c[5]} resized=${c[6]} changed_inputs=${c[7]} other_miss=${c[8]} first_pass=${c[9]} new_box=${c[10]} open=${c[11]} backoff=${c[12]}')
}
