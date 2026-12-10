// Copyright (c) 2026, Ladybird contributors
//
// SPDX-License-Identifier: BSD-2-Clause

module layout

import css
import dom
import layout.tablecoverage
import os
import platform
import processmetrics

const legacy_table_cell_fixup = os.getenv('VOX_LEGACY_TABLE_CELL_FIXUP') == '1'

fn table_track_group(display css.Display) bool {
	return display.is_table_row_group() || display.is_table_header_group()
		|| display.is_table_footer_group() || display.is_table_column_group()
}

fn proper_table_child(node &Node) bool {
	// Authored table-internal children can already have been blockified by
	// absolute positioning. Keep their original table role visible to fixup.
	display := if node.is_anonymous() {
		node.display()
	} else {
		node.display_before_box_type_transformation()
	}
	return table_track_group(display) || display.is_table_row() || display.is_table_column()
		|| display.is_table_caption()
}

fn table_non_root_box(node &Node) bool {
	if !node.is_box() || !node.has_style() {
		return false
	}
	display := node.display()
	return display.is_table_row() || display.is_table_column()
		|| display.is_table_row_group() || display.is_table_header_group()
		|| display.is_table_footer_group() || display.is_table_column_group()
		|| display.is_table_cell() || display.is_table_caption()
}

fn tabular_container(node &Node) bool {
	if !node.is_box() || !node.has_style() {
		return false
	}
	display := node.display()
	return display.is_table_inside() || display.is_table_row()
		|| display.is_table_row_group() || display.is_table_header_group()
		|| display.is_table_footer_group()
}

fn ignorable_table_whitespace(node &Node) bool {
	if text := node.as_text_node() {
		return string_is_ascii_whitespace(text.source_text_)
	}
	// Tree construction has already collected inline text runs in anonymous
	// block containers. For the table fixup whitespace rules that anonymous
	// wrapper is transparent: a wrapper containing only collapsible whitespace
	// is the same ignorable sequence as its text descendants.
	if !node.is_anonymous() || !node.has_children() {
		return false
	}
	for child in node.children() {
		if !ignorable_table_whitespace(child) {
			return false
		}
	}
	return true
}

enum AnonymousTableBoxKind {
	box
	cell
}

fn anonymous_table_box(document &dom.Document, parent &Node, display css.Display, kind AnonymousTableBoxKind) &Node {
	style := parent.computed_values().clone_for_anonymous_with_display(display)
	mut wrapper := if kind == .cell {
		unsafe { &Node(BlockContainer.new(document, none, style)) }
	} else {
		unsafe { &Node(Box.new(document, none, style)) }
	}
	wrapper.anonymous_ = true
	return wrapper
}

fn flush_table_fixup_sequence(mut rebuilt []&Node, mut sequence []&Node, parent &Node, document &dom.Document, matcher fn (&Node) bool, display css.Display, kind AnonymousTableBoxKind) {
	if sequence.len == 0 {
		return
	}
	// Whitespace after the last matching table-internal box stays outside the
	// generated wrapper. Only whitespace between two such boxes is discarded.
	mut trailing_start := sequence.len
	for trailing_start > 0 && !matcher(sequence[trailing_start - 1]) {
		trailing_start--
	}
	trailing := sequence[trailing_start..].clone()
	sequence.trim(trailing_start)
	mut all_whitespace := true
	for child in sequence {
		if !ignorable_table_whitespace(child) {
			all_whitespace = false
			break
		}
	}
	if all_whitespace {
		rebuilt << sequence
		rebuilt << trailing
		sequence.clear()
		return
	}
	mut wrapper := anonymous_table_box(document, parent, display, kind)
	wrapper_style := wrapper.as_node_with_style() or { return }
	attach_children_maintaining_inline_invariant(mut wrapper, sequence.clone(), document, wrapper_style.computed_values())
	rebuilt << wrapper
	rebuilt << trailing
	sequence.clear()
}

fn wrap_table_child_sequences(mut parent Node, document &dom.Document, matcher fn (&Node) bool, display css.Display, kind AnonymousTableBoxKind) {
	// All callers use table-role predicates. Without a matching child, no
	// sequence can start and rebuilding would keep the same child sequence.
	mut needs_wrapper := false
	for child in parent.children_ {
		if matcher(child) {
			needs_wrapper = true
			break
		}
	}
	if !needs_wrapper {
		return
	}
	original := parent.children_.clone()
	mut rebuilt := []&Node{}
	mut sequence := []&Node{}
	for child in original {
		if matcher(child) || (sequence.len > 0 && ignorable_table_whitespace(child)) {
			sequence << child
			continue
		}
		flush_table_fixup_sequence(mut rebuilt, mut sequence, parent, document, matcher, display, kind)
		rebuilt << child
	}
	flush_table_fixup_sequence(mut rebuilt, mut sequence, parent, document, matcher, display, kind)
	parent.replace_children(rebuilt)
}

fn table_not_proper_child(node &Node) bool {
	return !node.has_style() || !proper_table_child(node)
}

fn table_not_row(node &Node) bool {
	return !node.has_style() || !node.display().is_table_row()
}

fn table_not_cell(node &Node) bool {
	return !node.has_style() || !node.display().is_table_cell()
}

fn table_is_cell(node &Node) bool {
	return node.has_style() && node.display().is_table_cell()
}

fn table_is_row(node &Node) bool {
	return node.has_style() && node.display().is_table_row()
}

fn table_is_proper_child(node &Node) bool {
	return node.has_style() && proper_table_child(node)
}

fn remove_irrelevant_table_children(mut node Node) {
	if node.table_fixup_skip_ { return }
	if !node.has_children() { return }
	// SVG display values must not discard SVG descendants either. Continue
	// visiting descendants so foreignObject still receives ordinary CSS fixup.
	if node.is_svg_box() || node.is_svg_svg_box() {
		for child in node.children_ {
			mut mutable_child := unsafe { &Node(child) }
			remove_irrelevant_table_children(mut mutable_child)
		}
		return
	}
	if node.display().is_table_column() {
		node.replace_children([]&Node{})
		return
	} else if node.display().is_table_column_group() {
		mut kept := []&Node{}
		mut removed := false
		for index, child in node.children_ {
			if !child.display().is_table_column() {
				if !removed {
					kept = node.children_[..index].clone()
					removed = true
				}
			} else if removed {
				kept << child
			}
		}
		if removed { node.replace_children(kept) }
	}
	// Discard whitespace between two table-internal siblings. Also discard
	// leading/trailing whitespace of tabular containers when its immediate
	// sibling, if any, is table-internal (CSS Tables fixup step 1).
	mut kept := []&Node{}
	mut removed := false
	for index, child in node.children_ {
		if ignorable_table_whitespace(child) {
			previous_is_table_non_root := index > 0 && table_non_root_box(node.children_[index - 1])
			next_is_table_non_root := index + 1 < node.children_.len
				&& table_non_root_box(node.children_[index + 1])
			between_table_non_roots := previous_is_table_non_root && next_is_table_non_root
			at_tabular_edge := child.is_box() && tabular_container(node)
				&& (index == 0 || index == node.children_.len - 1)
				&& (index == 0 || previous_is_table_non_root)
				&& (index + 1 == node.children_.len || next_is_table_non_root)
			if between_table_non_roots || at_tabular_edge {
				if !removed {
					kept = node.children_[..index].clone()
					removed = true
				}
				continue
			}
		}
		if removed { kept << child }
	}
	if removed {
		node.replace_children(kept)
	}
	// Recursion changes each child's descendants, never this child vector.
	for child in node.children_ {
		mut mutable_child := unsafe { &Node(child) }
		remove_irrelevant_table_children(mut mutable_child)
	}
}

fn generate_table_child_wrappers(mut node Node, document &dom.Document) {
	if node.table_fixup_skip_ { return }
	// Each recursive call changes its own descendants, never this child vector.
	for child in node.children_ {
		mut mutable_child := unsafe { &Node(child) }
		generate_table_child_wrappers(mut mutable_child, document)
	}
	// SVG derives its box types from elements. Do not introduce anonymous
	// CSS table boxes inside SVG content; recurse through foreignObject above.
	if node.is_svg_box() || node.is_svg_svg_box() { return }
	if node.display().is_table_inside() {
		wrap_table_child_sequences(mut node, document, table_not_proper_child, css.Display.from_internal(.table_row), .box)
	}
	if node.display().is_table_row_group() || node.display().is_table_header_group()
		|| node.display().is_table_footer_group() {
		wrap_table_child_sequences(mut node, document, table_not_row, css.Display.from_internal(.table_row), .box)
	}
	if node.display().is_table_row() {
		wrap_table_child_sequences(mut node, document, table_not_cell, css.Display.from_internal(.table_cell), .cell)
	}
}

fn generate_missing_table_parents(mut node Node, document &dom.Document) {
	if node.table_fixup_skip_ { return }
	node_is_svg_content := node.is_svg_box() || node.is_svg_svg_box()
	if !node_is_svg_content && !node.display().is_table_row() {
		wrap_table_child_sequences(mut node, document, table_is_cell, css.Display.from_internal(.table_row), .box)
	}
	if !node_is_svg_content && !node.display().is_table_inside()
		&& !node.display().is_table_row_group() && !node.display().is_table_header_group()
		&& !node.display().is_table_footer_group() && !node.display().is_table_column_group() {
		display := if node.display().is_inline_outside() {
			css.Display.from_short(.inline_table)
		} else {
			css.Display.from_short(.table)
		}
		wrap_table_child_sequences(mut node, document, table_is_row, display, .box)
		wrap_table_child_sequences(mut node, document, table_is_proper_child, display, .box)
	}
	for child in node.children_.clone() {
		mut mutable_child := unsafe { &Node(child) }
		generate_missing_table_parents(mut mutable_child, document)
	}
}

// The anonymous table wrapper box for a table root: the wrapper takes the
// properties CSS 2 assigns it and the table box keeps the rest.
fn wrap_table_root(child &Node, document &dom.Document) &Node {
	child_styled := child.as_node_with_style() or { return child }
	element_style := unsafe { &css.ComputedProperties(child_styled.computed_values()) }
	table_style, style := element_style.table_box_and_wrapper_properties()
	mut mutable_child_style := unsafe { &NodeWithStyle(child_styled) }
	mutable_child_style.computed_values_ = computed_values_in_layout_coordinates(table_style, document)
	mut wrapper := unsafe { &Node(TableWrapper.new(document, none, style)) }
	wrapper.anonymous_ = true
	wrapper.append_child(child)
	mut table_root := unsafe { &Node(child) }
	table_root.set_has_been_wrapped_in_table_wrapper(true)
	return wrapper
}

fn wrap_table_roots(mut node Node, document &dom.Document) {
	if node.table_fixup_skip_ { return }
	mut rebuilt := []&Node{}
	for child in node.children_.clone() {
		if child.display().is_table_inside() && !node.is_table_wrapper()
			&& !node.is_svg_box() && !node.is_svg_svg_box() {
			rebuilt << wrap_table_root(child, document)
		} else {
			rebuilt << child
		}
	}
	node.replace_children(rebuilt)
	for child in node.children_.clone() {
		mut mutable_child := unsafe { &Node(child) }
		wrap_table_roots(mut mutable_child, document)
	}
}

fn append_missing_table_cells(mut table Node, document &dom.Document) {
	mut rows := []&Node{}
	collect_typed_table_rows(table, mut rows)
	placements, column_count := calculate_table_cell_placements(rows)
	if column_count == 0 {
		return
	}
	stage := processmetrics.begin_thread_instruction_substage('table_missing_cell_fixup')
	defer { stage.finish() }
	mut coverage := []bool{}
	mut scratch := platform.ThreadScratchScope{}
	if !legacy_table_cell_fixup && tablecoverage.use_dense_coverage(rows.len, column_count) {
		scratch = platform.begin_thread_scratch('table cell coverage')
		coverage_stage := processmetrics.begin_thread_instruction_substage('table_cell_coverage')
		spans := placements.map(tablecoverage.CellSpan{row: it.row, column: it.column,
			row_span: it.row_span, column_span: it.column_span})
		coverage = tablecoverage.build(spans, rows.len, column_count)
		coverage_stage.finish()
		// The new anonymous cells belong to the layout tree, outside scratch.
		scratch.leave()
	}
	defer { scratch.finish() }
	for row_index, row in rows {
		mut mutable_row := unsafe { &Node(row) }
		mut template := ?&Node(none)
		if coverage.len != 0 {
			offset := row_index * column_count
			for column in 0 .. column_count {
				if !coverage[offset + column] {
					template = append_missing_table_cell(mut mutable_row, document, template)
				}
			}
			continue
		}
		mut occupied := map[int]bool{}
		for placement in placements {
			if row_index >= placement.row && row_index < placement.row + placement.row_span {
				for column in placement.column .. placement.column + placement.column_span {
					occupied[column] = true
				}
			}
		}
		for column in 0 .. column_count {
			if occupied[column] {
				continue
			}
			template = append_missing_table_cell(mut mutable_row, document, template)
		}
	}
}

// Returns the appended cell. The missing cells of one row have the same
// anonymous style; a later one shares the resolved values of `template`, the
// row's first, instead of resolving that style again. Hacker News's spacer
// rows each need three, which cost about 150K instructions apiece to resolve.
fn append_missing_table_cell(mut row Node, document &dom.Document, template ?&Node) &Node {
	mut shared_values := unsafe { &css.ComputedValues(nil) }
	if first := template {
		if styled := first.as_node_with_style() { shared_values = styled.computed_values_ }
	}
	mut cell := if shared_values != unsafe { nil } {
		mut shared := unsafe { &Node(BlockContainer.with_resolved_values(document, none, shared_values)) }
		shared.anonymous_ = true
		shared
	} else {
		anonymous_table_box(document, row, css.Display.from_internal(.table_cell), .cell)
	}
	cell.set_is_missing_table_cell(true)
	if shared_values == unsafe { nil } {
		// Upstream centers a zero-height missing cell in its row.
		if styled := cell.as_node_with_style() {
			mut computed := unsafe { &css.MutableComputedValues(styled.computed_values()) }
			computed.set_vertical_align(.middle)
		}
	}
	row.append_child(cell)
	return cell
}

fn fix_missing_cells_in_tables(mut node Node, document &dom.Document) {
	if node.table_fixup_skip_ { return }
	if !node.is_svg_box() && !node.is_svg_svg_box() && node.display().is_table_inside() {
		append_missing_table_cells(mut node, document)
	}
	for child in node.children_.clone() {
		mut mutable_child := unsafe { &Node(child) }
		fix_missing_cells_in_tables(mut mutable_child, document)
	}
}

fn finalize_table_internal_child_classification(mut node Node) {
	if node.table_fixup_skip_ { return }
	display := node.display()
	if !node.is_svg_box() && !node.is_svg_svg_box()
		&& (display.is_table_inside() || display.is_table_row() || display.is_table_row_group()
			|| display.is_table_header_group() || display.is_table_footer_group()
			|| display.is_table_column() || display.is_table_column_group()) {
		// CSS table fixup leaves these boxes with table-internal children. The
		// anonymous rows/tables produced from an original inline run must not
		// retain the run's pre-fixup inline-child flag; only the generated table
		// cell owns that inline content.
		node.set_children_are_inline(false)
	}
	for child in node.children_.clone() {
		mut mutable_child := unsafe { &Node(child) }
		finalize_table_internal_child_classification(mut mutable_child)
	}
}

fn fixup_table_tree(mut root Node, document &dom.Document) {
	// Only the saved flags belong to this workspace. Fixup itself can create
	// live anonymous boxes, so restore the caller's allocator before running it.
	scratch := platform.begin_thread_scratch('table fixup flags')
	mut flags := []TableFixupSkipFlag{}
	mark_table_fixup_subtrees(mut root, mut flags)
	scratch.leave()
	defer {
		for flag in flags {
			mut node := unsafe { &Node(flag.node) }
			node.table_fixup_skip_ = flag.previous
		}
		scratch.finish()
	}
	fixup_table_tree_full(mut root, document)
}

struct TableFixupSkipFlag {
	node &Node
	previous bool
}

// Every table fixup rule is an identity on a subtree without table or
// table-internal boxes. Prove that once, rather than cloning and rewriting its
// child vectors during each rule. Newly generated wrappers stay on the full
// path; flags are scoped to this invocation and restored before returning.
fn mark_table_fixup_subtrees(mut node Node, mut flags []TableFixupSkipFlag) bool {
	display := node.display()
	mut no_tables := !display.is_table_inside() && !display.is_table_cell()
		&& !proper_table_child(node)
	for child in node.children_ {
		mut mutable_child := unsafe { &Node(child) }
		if !mark_table_fixup_subtrees(mut mutable_child, mut flags) { no_tables = false }
	}
	flags << TableFixupSkipFlag{node: unsafe { &node }, previous: node.table_fixup_skip_}
	node.table_fixup_skip_ = no_tables
	return no_tables
}

fn fixup_table_tree_full(mut root Node, document &dom.Document) {
	remove_irrelevant_table_children(mut root)
	generate_table_child_wrappers(mut root, document)
	// A row generated by the first rule can itself require cells from the
	// third rule. Run the child-wrapper pass again over those new boxes.
	generate_table_child_wrappers(mut root, document)
	generate_missing_table_parents(mut root, document)
	fix_missing_cells_in_tables(mut root, document)
	finalize_table_internal_child_classification(mut root)
	wrap_table_roots(mut root, document)
}
