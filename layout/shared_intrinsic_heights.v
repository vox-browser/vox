module layout

import css
import os

// A single-line row flex container's min-content and max-content block
// sizes are its items' largest min-content and max-content block
// contributions (css-flexbox-1 §9.9.2). A grid's are its row tracks sized
// under each constraint (css-grid-2 §12); with at most one flexible row, both
// constraints size the rows from the same item contributions here. When every
// in-flow item has equal min- and max-content block sizes at its inline size,
// so does the container, and the max-content measurement answers both.
// VOX_LAYOUT_VERIFY_FLEX_GRID_INTRINSIC_HEIGHTS=1 measures both and reports a
// difference; VOX_LAYOUT_SPLIT_FLEX_GRID_INTRINSIC_HEIGHTS=1 keeps them apart.
// Block containers and tables already share them (calculate_min_content_height).
const share_flex_grid_intrinsic_heights = os.getenv('VOX_LAYOUT_SPLIT_FLEX_GRID_INTRINSIC_HEIGHTS') != '1'
const verify_flex_grid_intrinsic_heights = os.getenv('VOX_LAYOUT_VERIFY_FLEX_GRID_INTRINSIC_HEIGHTS') == '1'

const shared_intrinsic_height_depth_limit = 64

// Whether `node` is a row flex or grid container whose intrinsic block sizes
// coincide, so calculate_min_content_height() can reuse the max-content one.
fn flex_grid_shares_intrinsic_heights(node &Node, box &Box) bool {
	if !share_flex_grid_intrinsic_heights || box.has_preferred_aspect_ratio() { return false }
	display := node.display()
	if !display.is_flex_inside() && !display.is_grid_inside() { return false }
	return intrinsic_block_sizes_coincide(node, 0)
}

fn intrinsic_block_sizes_coincide(node &Node, depth int) bool {
	if depth > shared_intrinsic_height_depth_limit || !node.has_style() { return false }
	computed := node.computed_values()
	if computed.writing_mode() != .horizontal_tb { return false }
	if node.is_replaced_box() {
		// A natural height or ratio sets the height from the used width.
		box := node.as_box() or { return false }
		return box.auto_content_box_size().height != none || box.has_preferred_aspect_ratio()
	}
	if node.is_svg_box() || node.is_fieldset_box() { return false }
	display := node.display()
	if display.is_flex_inside() {
		if display.is_webkit_box_inside() { return false }
		if box := node.as_box() {
			if box.has_preferred_aspect_ratio() { return false }
			if column_flex_shares_intrinsic_heights(node, box) { return true }
		}
		if computed.flex_wrap() != .nowrap
			|| computed.effective_flex_direction() !in [.row, .row_reverse] {
			return false
		}
		return in_flow_children_coincide(node, depth)
	}
	if display.is_grid_inside() {
		if display.is_grid_lanes_inside() || !computed.grid_auto_flow().row { return false }
		if node.as_box() or { return false }.has_preferred_aspect_ratio() { return false }
		if !grid_rows_size_alike(computed) { return false }
		return in_flow_children_coincide(node, depth)
	}
	if display.is_table_inside() || node.is_table_wrapper() { return true }
	return node.is_block_container()
}

// An item's percentage block size resolves against the line or rows the
// constraint sized, so it can differ between the two measurements.
fn in_flow_children_coincide(node &Node, depth int) bool {
	for child in node.children() {
		if !child.has_style() { continue }
		if child.is_absolutely_positioned() { continue }
		computed := child.computed_values()
		if computed.height().contains_percentage() || computed.min_height().contains_percentage()
			|| computed.max_height().contains_percentage() {
			return false
		}
		if !intrinsic_block_sizes_coincide(child, depth + 1) { return false }
	}
	return true
}

// Rows sized under a min-content constraint keep fixed-minimum flexible
// tracks at their items' heights (grid_flexible_minimum_phase_dominates), so
// one flexible row ends at the same size under either constraint. Several
// flexible rows share the leftover space in proportion only under a
// max-content constraint.
fn grid_rows_size_alike(computed &css.ComputedValues) bool {
	if computed.grid_auto_rows().is_subgrid() || flexible_track_count(computed.grid_auto_rows()) != 0 {
		return false
	}
	rows := computed.grid_template_rows()
	return !rows.is_subgrid() && flexible_track_count(rows) <= 1
}

// Flexible tracks in `list`, or 2 when a repetition cannot be counted.
fn flexible_track_count(list css.GridTrackSizeList) int {
	mut count := 0
	for track in list.track_list() {
		if track.is_repeat() {
			repeat := track.repeat()
			inner := flexible_track_count(repeat.grid_track_size_list)
			if inner == 0 { continue }
			if !repeat.is_fixed() { return 2 }
			count += inner * int(repeat.repeat_count())
		} else if track.is_minmax() {
			minmax := track.minmax()
			if minmax.min_grid_size().is_flexible_length() || minmax.max_grid_size().is_flexible_length() {
				count++
			}
		} else if track.grid_size().is_flexible_length() {
			count++
		}
		if count > 1 { return count }
	}
	return count
}
