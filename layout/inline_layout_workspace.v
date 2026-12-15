@[has_globals]
module layout

import os
import platform

// Allocation lifetime is independent of line-cache reuse. Generated text,
// shadow content and ordinary breaks can use a closed workspace even when
// their inputs cannot be retained as a reusable layout-cache entry.
fn inline_layout_workspace_is_closed(node &Node, root bool) bool {
	return check_inline_workspace(node, root, false)
}

// A disposable intrinsic width needs both a closed workspace and independent
// horizontal sizing. Check both on the same descent. Unstyled descendants
// read the same computed values as their already checked parent.
fn check_inline_workspace(node &Node, root bool, check_width bool) bool {
	if node.is_svg_box() || node.is_replaced_box() || node.is_atomic_inline()
		|| node.is_floating() || node.is_positioned() || node.is_list_item_box()
		|| node.is_list_item_marker_box() {
		return false
	}
	if root {
		if !node.display().is_flow_inside()
			|| node.computed_values().writing_mode() != .horizontal_tb
			|| line_clamp_is_active(node.computed_values()) {
			return false
		}
	} else if !node.is_text_node() && !node.is_inline_node() && !node.is_break_node() {
		return false
	}
	if node.is_break_node() && node.computed_values().clear() != .none_ {
		return false
	}
	if metrics := node.as_node_with_style_and_box_model_metrics() {
		if metrics.continuation_of_node() != none { return false }
	}
	if text := node.as_text_node() {
		if text.first_letter_ != none || text.source_range_length_ != none
			|| text.is_empty_editable_ || text.produces_line_box_fragment_when_empty_ {
			return false
		}
	}
	if check_width && (root || node.has_style()) && !inline_style_allows_width_only(node) {
		return false
	}
	for child in node.children() {
		if !check_inline_workspace(child, false, check_width) { return false }
	}
	return true
}

// The closed inline algorithm only publishes lines, fragments and glyph runs.
// Nodes and fonts already have their own retained owners. Collect run identities
// before entering that owner so the temporary deduplication table stays local.
fn own_inline_layout_lines(lines []LineBox) []LineBox {
	return clone_inline_layout_lines(lines, true)
}

fn index_layout_glyph_run(run &platform.GlyphRun, mut indexes map[u64]int,
	mut runs []&platform.GlyphRun) {
	key := u64(voidptr(run))
	if key in indexes { return }
	indexes[key] = runs.len
	runs << run
}

const retain_layout_glyph_map = os.getenv('VOX_RETAIN_LAYOUT_GLYPH_MAP') == '1'
const trace_layout_glyph_copies = os.getenv('VOX_TRACE_LAYOUT_GLYPH_COPIES') == '1'
const small_layout_run_capacity = 8
__global small_layout_copy_count u64

// Count references, including intrinsic runs, as an upper bound on distinct
// identities. Large exports still build their index outside retained storage.
fn small_layout_run_set(lines []LineBox) bool {
	mut remaining := small_layout_run_capacity
	for i in 0 .. lines.len {
		line := &lines[i]
		for j in 0 .. line.fragments_.len {
			fragment := &line.fragments_[j]
			if fragment.glyph_run_ != none { remaining-- }
			if !isnil(fragment.intrinsic_glyph_runs_) {
				remaining -= fragment.intrinsic_glyph_runs_.runs.len
			}
			if remaining < 0 { return false }
		}
	}
	return true
}

struct SmallLayoutRunCopies {
mut:
	count int
	keys [small_layout_run_capacity]u64
	copies [small_layout_run_capacity]&platform.GlyphRun
}

fn (mut runs SmallLayoutRunCopies) owned(source &platform.GlyphRun) &platform.GlyphRun {
	key := u64(voidptr(source))
	for i in 0 .. runs.count {
		if runs.keys[i] == key { return runs.copies[i] }
	}
	copy := source.clone_for_layout()
	runs.keys[runs.count] = key
	runs.copies[runs.count] = copy
	runs.count++
	return copy
}

struct IndexedLayoutRunCopies {
	indexes map[u64]int
	copies []&platform.GlyphRun
}

fn (runs &IndexedLayoutRunCopies) owned(source &platform.GlyphRun) &platform.GlyphRun {
	return runs.copies[runs.indexes[u64(voidptr(source))]]
}

fn clone_inline_layout_lines(lines []LineBox, into_document bool) []LineBox {
	if !retain_layout_glyph_map && small_layout_run_set(lines) {
		if trace_layout_glyph_copies {
			small_layout_copy_count++
			if small_layout_copy_count % 1024 == 1 {
				eprintln('VOX_SMALL_LAYOUT_COPY count=${small_layout_copy_count}')
			}
		}
		if lines.len == 0 { return []LineBox{} }
		mut retained := if into_document {
			platform.enter_retained_allocations()
		} else {
			platform.RetainedAllocationScope{}
		}
		defer { retained.finish() }
		mut runs := SmallLayoutRunCopies{}
		return copy_layout_lines_with_runs(lines, mut runs)
	}
	mut run_indexes := map[u64]int{}
	mut source_runs := []&platform.GlyphRun{}
	for line_index in 0 .. lines.len {
		line := unsafe { &lines[line_index] }
		for fragment_index in 0 .. line.fragments_.len {
			fragment := unsafe { &line.fragments_[fragment_index] }
			if run := fragment.glyph_run_ {
				index_layout_glyph_run(run, mut run_indexes, mut source_runs)
			}
			if !isnil(fragment.intrinsic_glyph_runs_) {
				for run in fragment.intrinsic_glyph_runs_.runs {
					index_layout_glyph_run(run, mut run_indexes, mut source_runs)
				}
			}
		}
	}
	mut owned_runs := []&platform.GlyphRun{len: source_runs.len, init: unsafe { nil }}
	mut retained := if into_document {
		platform.enter_retained_allocations()
	} else {
		platform.RetainedAllocationScope{}
	}
	defer { retained.finish() }
	for index in 0 .. source_runs.len {
		owned_runs[index] = source_runs[index].clone_for_layout()
	}
	mut runs := IndexedLayoutRunCopies{indexes: run_indexes, copies: owned_runs}
	return copy_layout_lines_with_runs(lines, mut runs)
}

fn copy_layout_lines_with_runs[T](lines []LineBox, mut copies T) []LineBox {
	mut result := []LineBox{cap: lines.len}
	for line_index in 0 .. lines.len {
		line := unsafe { &lines[line_index] }
		result << LineBox{
			...line
			fragments_:               []LineBoxFragment{cap: line.fragments_.len}
			static_position_markers_: line.static_position_markers_.clone()
		}
		mut owned_line := unsafe { &result[result.len - 1] }
		for fragment_index in 0 .. line.fragments_.len {
			fragment := unsafe { &line.fragments_[fragment_index] }
			mut run := ?&platform.GlyphRun(none)
			if source := fragment.glyph_run_ {
				run = copies.owned(source)
			}
			mut intrinsic_runs := unsafe { &IntrinsicGlyphRuns(nil) }
			if !isnil(fragment.intrinsic_glyph_runs_) {
				borrowed := fragment.intrinsic_glyph_runs_.runs
				mut runs := []&platform.GlyphRun{cap: borrowed.len}
				for source in borrowed {
					runs << copies.owned(source)
				}
				intrinsic_runs = &IntrinsicGlyphRuns{runs: runs}
			}
			mut ellipsis := ?string(none)
			if text := fragment.block_ellipsis_text_ { ellipsis = text.clone() }
			owned_line.fragments_ << LineBoxFragment{
				...fragment
				glyph_run_:           run
				intrinsic_glyph_runs_: intrinsic_runs
				block_ellipsis_text_: ellipsis
			}
		}
	}
	return result
}

// Both callers prove a closed ownership boundary. The separate cache-input
// walk additionally decides whether the completed result can be reused.
fn run_closed_inline_layout(mut state LayoutState, containing_block &BlockContainer,
	mut used UsedValues, mode LayoutMode, space AvailableSpace,
	context ?&BlockFormattingContext) InlineFormattingResult {
	document := unsafe { &Node(containing_block) }.document()
	if geometry_measurement_depth != 0 || !cache_uses_entered_document_storage(document) {
		return run_uncached_inline_formatting_context(mut state, containing_block, mut used, mode,
			space, context)
	}
	mut workspace := begin_document_geometry_scratch(document)
	if !workspace.active {
		return run_uncached_inline_formatting_context(mut state, containing_block, mut used, mode,
			space, context)
	}
	defer { workspace.finish() }
	// clear_line_boxes() may reuse a previous private vector. The workspace must
	// never append to that vector or mutate an older retained geometry snapshot.
	used.line_boxes = []LineBox{}
	used.line_boxes_are_shared_ = false
	result := run_uncached_inline_formatting_context(mut state, containing_block, mut used, mode,
		space, context)
	// A measurement-cache hit already borrows immutable, document-owned lines
	// and glyph runs. Keep that owner and the normal writable-detachment guard.
	if !used.line_boxes_are_shared_ {
		// Most passes lay unchanged text out to the same lines. Share the
		// previous pass's immutable copy instead of publishing another one.
		if previous := previous_pass_line_boxes(state, unsafe { &NodeWithStyle(containing_block) }) {
			if published_line_boxes_equal(previous, used.line_boxes) {
				used.borrow_retained_line_boxes(previous)
				return result
			}
		}
		used.line_boxes = own_inline_layout_lines(used.line_boxes)
	}
	return result
}
