module layout

import css
import os
import painting
import svg
import platform

// Translation of Ladybird's Layout::LayoutState + LayoutState::UsedValues (Layout/LayoutState.h) — the
// per-box geometry produced by a formatting context: content size, offset within the containing block,
// and the used margin/border/padding/inset. The persistent Box holds no geometry; a formatting context
// reads/writes UsedValues in a LayoutState and commits them to paintables at the end.
//
// Rare SVG, grid, table, and static-position state is allocated only on first
// use so the per-node common case remains compact.

// https://www.w3.org/TR/css-sizing-3/#available — a size can be constrained to min-/max-content.
pub enum SizeConstraint {
	none
	min_content
	max_content
}

struct GridSubgridAxisData {
 resolved bool
	tracks     []GridTrack
	line_names [][]css.GridLineName
	gap        CSSPixels
}

struct GridSubgridNodeData {
mut:
	columns ?GridSubgridAxisData
	rows    ?GridSubgridAxisData
}

@[heap]
struct UsedValuesGridGeometry {
mut:
	columns           []CSSPixels
	rows              []CSSPixels
	column_line_names [][]string
	row_line_names    [][]string
}

@[heap]
struct UsedValuesSvgGeometry {
mut:
	path               ?svg.Path
	path_is_document_owned bool
	text_paint_origin  ?SVGTextPaintOrigin
	has_transforms     bool
	viewbox_transform  svg.AffineTransform
	local_transform    svg.AffineTransform
	transform          svg.AffineTransform
	viewport_transform ?svg.AffineTransform
	rendering_disabled bool
}

// Ordinary positioned and flex boxes can have rare scalar geometry. Allocate
// the larger SVG and grid payloads only for boxes that publish those values.
@[heap]
struct UsedValuesRareData {
mut:
	static_position_rect_         ?StaticPositionRect
	relative_inset_basis_width_   ?CSSPixels
	relative_inset_basis_height_  ?CSSPixels
	box_model_percentage_basis_ ?CSSPixels
 had_clearance_ bool
 collapsed_flow_margin_bottom_ ?CSSPixels
	abspos_containing_block_rect_ ?css.CSSPixelRect
	grid_geometry_               ?&UsedValuesGridGeometry
	used_grid_columns_are_subgrid bool
	used_grid_rows_are_subgrid    bool
	svg_geometry_                ?&UsedValuesSvgGeometry
	override_borders_data_        ?painting.BordersDataWithElementKind
	table_cell_coordinates_       ?painting.TableCellCoordinates
	uses_collapsing_borders_model_ bool
	is_collapsed_borders_table_box_ bool
	hidden_by_collapsed_columns_ bool
	has_line_clamp_point_         bool
	is_invisible_for_line_clamp_  bool
	clip_decided_by_parent_       ?css.CSSPixelRect
	derived_first_baseline_       ?CSSPixels
	derived_last_baseline_        ?CSSPixels
	derived_vertical_first_baseline_ ?CSSPixels
	derived_vertical_last_baseline_ ?CSSPixels
}

// Empty zero-capacity arrays have no writable backing storage to escape
// through the public grid getters. Retain eager copies for every other case.
fn (rare &UsedValuesRareData) can_share_for_measurement() bool {
	grid := rare.grid_geometry_ or { return true }
	return grid.columns.cap == 0 && grid.rows.cap == 0
		&& grid.column_line_names.cap == 0 && grid.row_line_names.cap == 0
}

fn (rare &UsedValuesRareData) clone() &UsedValuesRareData {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	mut copied := &UsedValuesRareData{...*rare}
	if grid := rare.grid_geometry_ {
		copied.grid_geometry_ = &UsedValuesGridGeometry{
			columns: grid.columns.clone()
			rows: grid.rows.clone()
			column_line_names: grid.column_line_names.clone()
			row_line_names: grid.row_line_names.clone()
		}
	}
	if geometry := rare.svg_geometry_ {
		copied.svg_geometry_ = &UsedValuesSvgGeometry{...*geometry}
	}
	return copied
}

@[heap]
pub struct UsedValues {
pub mut:
	node_                         &NodeWithStyle = unsafe { nil }
	containing_block_used_values_ ?&UsedValues
	content_width_                CSSPixels
	content_height_               CSSPixels
	has_definite_width_           bool
	has_definite_height_          bool
	width_constraint              SizeConstraint = .none
	height_constraint             SizeConstraint = .none
	// Offset from the top-left of the containing block's content area to this box's content area.
	offset css.CSSPixelPoint
	// Used values of the box-model edges.
	margin_left                  CSSPixels
	margin_right                 CSSPixels
	margin_top                   CSSPixels
	margin_bottom                CSSPixels
	border_left                  CSSPixels
	border_right                 CSSPixels
	border_top                   CSSPixels
	border_bottom                CSSPixels
	padding_left                 CSSPixels
	padding_right                CSSPixels
	padding_top                  CSSPixels
	padding_bottom               CSSPixels
	inset_left                   CSSPixels
	inset_right                  CSSPixels
	inset_top                    CSSPixels
	inset_bottom                 CSSPixels
	line_boxes                   []LineBox
	containing_line_box_fragment ?LineBoxFragmentCoordinate
	scrollable_overflow_rect_    ?css.CSSPixelRect
	has_scrollable_overflow_     bool
mut:
	rare_ ?&UsedValuesRareData
	rare_is_shared_ bool
	line_boxes_are_shared_ bool
	// Inline formatting publishes this small immutable scalar snapshot without
	// allocating the unrelated SVG, table, and grid state.
	inline_end_static_position_snapshot_ &StaticPositionRect = unsafe { nil }
	inline_end_snapshot_arena_ &MeasurementUsedValuesArena = unsafe { nil }
}

// Table layout derives row, row-group, table, and wrapper baselines. Other
// boxes never carry them, so they live with the rare state.
fn (mut u UsedValues) set_derived_baselines(first ?CSSPixels, last ?CSSPixels) {
	if first == none && last == none && u.rare_ == none {
		return
	}
	mut rare := u.ensure_rare_data()
	rare.derived_first_baseline_ = first
	rare.derived_last_baseline_ = last
}

fn (u &UsedValues) derived_first_baseline() ?CSSPixels {
	rare := u.rare_ or { return none }
	return rare.derived_first_baseline_
}

fn (u &UsedValues) derived_last_baseline() ?CSSPixels {
	rare := u.rare_ or { return none }
	return rare.derived_last_baseline_
}

fn (mut u UsedValues) set_derived_vertical_baselines(first ?CSSPixels, last ?CSSPixels) {
 if first == none && last == none && u.rare_ == none { return }
 mut rare := u.ensure_rare_data()
 rare.derived_vertical_first_baseline_ = first
 rare.derived_vertical_last_baseline_ = last
}

fn (u &UsedValues) derived_vertical_baseline(set BaselineSet) ?CSSPixels {
 rare := u.rare_ or { return none }
 return if set == .first { rare.derived_vertical_first_baseline_ } else { rare.derived_vertical_last_baseline_ }
}

fn (mut u UsedValues) ensure_rare_data() &UsedValuesRareData {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	if rare := u.rare_ {
		if u.rare_is_shared_ {
			owned := rare.clone()
			u.rare_ = owned
			u.rare_is_shared_ = false
			return owned
		}
		return rare
	}
	rare := &UsedValuesRareData{}
	u.rare_ = rare
	return rare
}

pub fn (u &UsedValues) has_rare_data() bool {
	return u.rare_ != none || u.inline_end_static_position_snapshot_ != unsafe { nil }
}

pub fn (u &UsedValues) has_line_clamp_point() bool {
	rare := u.rare_ or { return false }
	return rare.has_line_clamp_point_
}

fn (u &UsedValues) had_clearance() bool {
	rare := u.rare_ or { return false }
	return rare.had_clearance_
}

fn (mut u UsedValues) set_had_clearance(value bool) {
	if u.had_clearance() == value { return }
	mut rare := u.ensure_rare_data()
	rare.had_clearance_ = value
}

pub fn (mut u UsedValues) set_has_line_clamp_point(value bool) {
	if u.has_line_clamp_point() == value { return }
	mut rare := u.ensure_rare_data()
	rare.has_line_clamp_point_ = value
}

pub fn (u &UsedValues) is_invisible_for_line_clamp() bool {
	rare := u.rare_ or { return false }
	return rare.is_invisible_for_line_clamp_
}

pub fn (mut u UsedValues) set_invisible_for_line_clamp(value bool) {
	if u.is_invisible_for_line_clamp() == value { return }
	mut rare := u.ensure_rare_data()
	rare.is_invisible_for_line_clamp_ = value
	rare.clip_decided_by_parent_ = if value { ?css.CSSPixelRect(css.CSSPixelRect{}) } else { none }
}

fn (u &UsedValues) clip_decided_by_parent() ?css.CSSPixelRect {
	rare := u.rare_ or { return none }
	return rare.clip_decided_by_parent_
}

fn (mut u UsedValues) set_clip_decided_by_parent(clip ?css.CSSPixelRect) {
	if u.clip_decided_by_parent() == clip { return }
	mut rare := u.ensure_rare_data()
	rare.clip_decided_by_parent_ = clip
}

pub fn (u &UsedValues) node() &NodeWithStyle {
	return u.node_
}

pub fn (u &UsedValues) containing_block_used_values() ?&UsedValues {
	return u.containing_block_used_values_
}

pub fn (u &UsedValues) use_collapsing_borders_model() bool {
	rare := u.rare_ or { return false }
	return rare.uses_collapsing_borders_model_
}

pub fn (mut u UsedValues) set_use_collapsing_borders_model(value bool) {
	if u.use_collapsing_borders_model() == value { return }
	mut rare := u.ensure_rare_data()
	rare.uses_collapsing_borders_model_ = value
}

pub fn (u &UsedValues) is_collapsed_borders_table_box() bool {
	rare := u.rare_ or { return false }
	return rare.is_collapsed_borders_table_box_
}

pub fn (mut u UsedValues) set_is_collapsed_borders_table_box(value bool) {
	if u.is_collapsed_borders_table_box() == value { return }
	mut rare := u.ensure_rare_data()
	rare.is_collapsed_borders_table_box_ = value
}

// CSS 2.2 removes a table cell from the display when every column that it
// spans has visibility: collapse. Layout still measures the cell, while the
// retained paint tree uses this bit to omit the cell and its descendants.
pub fn (u &UsedValues) hidden_by_collapsed_columns() bool {
	rare := u.rare_ or { return false }
	return rare.hidden_by_collapsed_columns_
}

pub fn (mut u UsedValues) set_hidden_by_collapsed_columns(value bool) {
	if u.hidden_by_collapsed_columns() == value { return }
	mut rare := u.ensure_rare_data()
	rare.hidden_by_collapsed_columns_ = value
}

pub fn (u &UsedValues) override_borders_data() ?painting.BordersDataWithElementKind {
	rare := u.rare_ or { return none }
	return rare.override_borders_data_
}

pub fn (mut u UsedValues) set_override_borders_data(override_borders_data painting.BordersDataWithElementKind) {
	mut rare := u.ensure_rare_data()
	rare.override_borders_data_ = override_borders_data
	rare.uses_collapsing_borders_model_ = true
}

pub fn (mut u UsedValues) clear_override_borders_data() {
	mut rare := u.ensure_rare_data()
	rare.override_borders_data_ = none
}

pub fn (u &UsedValues) table_cell_coordinates() ?painting.TableCellCoordinates {
	rare := u.rare_ or { return none }
	return rare.table_cell_coordinates_
}

pub fn (mut u UsedValues) set_table_cell_coordinates(table_cell_coordinates painting.TableCellCoordinates) {
	mut rare := u.ensure_rare_data()
	rare.table_cell_coordinates_ = table_cell_coordinates
}

fn (u &UsedValues) grid_geometry() ?&UsedValuesGridGeometry {
	rare := u.rare_ or { return none }
	return rare.grid_geometry_
}

// The setters enter the owner before publishing grid data and its arrays.
fn (mut u UsedValues) ensure_grid_geometry() &UsedValuesGridGeometry {
	mut rare := u.ensure_rare_data()
	if grid := rare.grid_geometry_ { return grid }
	grid := &UsedValuesGridGeometry{}
	rare.grid_geometry_ = grid
	return grid
}

pub fn (mut u UsedValues) set_grid_template_columns(columns []CSSPixels) {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	mut grid := u.ensure_grid_geometry()
	grid.columns = columns.clone()
}

pub fn (u &UsedValues) grid_template_columns() []CSSPixels {
	grid := u.grid_geometry() or { return []CSSPixels{} }
	return grid.columns
}

// getComputedStyle() reports the used grid-template sizes and explicit line
// names, so the grid formatting context retains them in rare layout state.
pub fn (mut u UsedValues) set_grid_template_rows(rows []CSSPixels) {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	mut grid := u.ensure_grid_geometry()
	grid.rows = rows.clone()
}

pub fn (u &UsedValues) grid_template_rows() []CSSPixels {
	grid := u.grid_geometry() or { return []CSSPixels{} }
	return grid.rows
}

pub fn (mut u UsedValues) set_grid_line_names(columns [][]string, rows [][]string) {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	mut grid := u.ensure_grid_geometry()
	grid.column_line_names = own_grid_line_names(columns)
	grid.row_line_names = own_grid_line_names(rows)
}

fn own_grid_line_names(source [][]string) [][]string {
	mut result := [][]string{cap: source.len}
	for line in source {
		mut names := []string{cap: line.len}
		for name in line { names << name.clone() }
		result << names
	}
	return result
}

pub fn (u &UsedValues) grid_column_line_names() [][]string {
	grid := u.grid_geometry() or { return [][]string{} }
	return grid.column_line_names
}

pub fn (u &UsedValues) grid_row_line_names() [][]string {
	grid := u.grid_geometry() or { return [][]string{} }
	return grid.row_line_names
}

pub fn (mut u UsedValues) set_grid_subgridded_axes(columns bool, rows bool) {
	if u.grid_columns_are_subgrid() == columns && u.grid_rows_are_subgrid() == rows { return }
	mut rare := u.ensure_rare_data()
	rare.used_grid_columns_are_subgrid = columns
	rare.used_grid_rows_are_subgrid = rows
}

pub fn (u &UsedValues) grid_columns_are_subgrid() bool {
	rare := u.rare_ or { return false }
	return rare.used_grid_columns_are_subgrid
}

pub fn (u &UsedValues) grid_rows_are_subgrid() bool {
	rare := u.rare_ or { return false }
	return rare.used_grid_rows_are_subgrid
}

// Flex/Grid call FormattingContext::compute_inset() with the resolved item's
// containing-area size. Preserve that explicit percentage basis instead of
// substituting the parent box.
pub fn (mut u UsedValues) set_relative_inset_basis(width CSSPixels, height CSSPixels) {
	mut rare := u.ensure_rare_data()
	rare.relative_inset_basis_width_ = width
	rare.relative_inset_basis_height_ = height
}

pub fn (u &UsedValues) relative_inset_basis_width() ?CSSPixels {
	rare := u.rare_ or { return none }
	return rare.relative_inset_basis_width_
}

pub fn (u &UsedValues) relative_inset_basis_height() ?CSSPixels {
	rare := u.rare_ or { return none }
	return rare.relative_inset_basis_height_
}

fn (mut u UsedValues) set_box_model_percentage_basis(value CSSPixels) {
 mut rare := u.ensure_rare_data()
 rare.box_model_percentage_basis_ = value
}

fn (u &UsedValues) box_model_percentage_basis() ?CSSPixels {
 rare := u.rare_ or { return none }
 return rare.box_model_percentage_basis_
}

fn (mut u UsedValues) set_collapsed_flow_margin_bottom(value ?CSSPixels) {
 if value==none && u.rare_==none { return }
 mut rare := u.ensure_rare_data()
 rare.collapsed_flow_margin_bottom_=value
}

fn (u &UsedValues) collapsed_flow_margin_bottom() ?CSSPixels {
 rare := u.rare_ or { return none }
 return rare.collapsed_flow_margin_bottom_
}

pub fn (u &UsedValues) scrollable_overflow_rect() ?css.CSSPixelRect {
	return u.scrollable_overflow_rect_
}

pub fn (u &UsedValues) has_scrollable_overflow() bool {
	return u.has_scrollable_overflow_
}

pub fn (mut u UsedValues) set_containing_block_used_values(containing_block ?&UsedValues) {
	u.containing_block_used_values_ = containing_block
}

// LayoutState::UsedValues::set_node(). Resolve every generally-definite size
// before a formatting context runs. Formatting-context-specific definiteness
// is still established later by set_content_width()/set_content_height(), as
// in LibWeb.
fn (mut u UsedValues) set_node(node &NodeWithStyle, containing_block_used_values ?&UsedValues) {
	u.node_ = node
	u.containing_block_used_values_ = containing_block_used_values
	computed := node.computed_values()

	if width := resolve_definite_size(node, computed, computed.size_value(.width), containing_block_used_values, true, u) {
		// Constraints clamp a resolved axis; an indefinite axis has no size to
		// clamp until its formatting context resolves it later.
		minimum_width := computed.size_value(.min_width)
		min_width := if minimum_width.is_auto() && !size_has_keyword_calc_size(minimum_width) {
			?CSSPixels(none)
		} else {
			resolve_definite_size(node, computed, minimum_width, containing_block_used_values, true, u)
		}
		max_width := resolve_definite_size(node, computed, computed.size_value(.max_width), containing_block_used_values, true, u)
		u.content_width_ = clamp_to_max_dimension_value(width)
		u.has_definite_width_ = true
		// The minimum wins when it is greater than the maximum.
		if maximum := max_width {
			if u.content_width_.raw_value() > maximum.raw_value() {
				u.content_width_ = clamp_to_max_dimension_value(maximum)
			}
		}
		if minimum := min_width {
			if u.content_width_.raw_value() < minimum.raw_value() {
				u.content_width_ = clamp_to_max_dimension_value(minimum)
			}
		}
	}
	if height := resolve_definite_size(node, computed, computed.size_value(.height), containing_block_used_values, false, u) {
		min_height := resolve_definite_size(node, computed, computed.size_value(.min_height), containing_block_used_values, false, u)
		max_height := resolve_definite_size(node, computed, computed.size_value(.max_height), containing_block_used_values, false, u)
		u.content_height_ = clamp_to_max_dimension_value(height)
		u.has_definite_height_ = true
		// The minimum wins when it is greater than the maximum.
		if maximum := max_height {
			if u.content_height_.raw_value() > maximum.raw_value() {
				u.content_height_ = clamp_to_max_dimension_value(maximum)
			}
		}
		if minimum := min_height {
			if u.content_height_.raw_value() < minimum.raw_value() {
				u.content_height_ = clamp_to_max_dimension_value(minimum)
			}
		}
	}
}

// Size resolves its actual payload, which can differ from its public tag.
// A missing payload and absolute/percentage leaves never read node metrics.
fn definite_size_needs_node_metrics(size css.Size) bool {
	if value := size.length_percentage_ {
		return !value.is_percentage() && !(value.is_length() && value.length().is_absolute())
	}
	return false
}

fn resolve_definite_size(node &NodeWithStyle, computed &css.ComputedProperties, size css.Size, containing_block_used_values ?&UsedValues, width bool, used_values &UsedValues) ?CSSPixels {
	// Automatic heights stay indefinite until their formatting context runs.
	if !width && size.is_auto() { return none }

	containing_block_has_definite_size := if containing_block := containing_block_used_values {
		if width {
			containing_block.has_definite_width()
		} else {
			containing_block.has_definite_height()
		}
	} else {
		false
	}

	if size.is_auto() {
		box_node := unsafe { &Node(node) }
		parent := box_node.parent() or { return none }
		// Stretch-fit makes only non-replaced block widths definite before
		// layout. A replaced box's automatic width remains content-based.
		if width && !box_node.is_replaced_box() && !box_node.is_floating()
			&& !box_node.is_absolutely_positioned() && computed.display().is_block_outside()
			&& !parent.is_floating()
			&& (parent.display().is_flow_root_inside() || parent.display().is_flow_inside()) {
			if containing_block := containing_block_used_values {
				if containing_block_has_definite_size {
					available_width := containing_block.content_width().to_double()
					resolved := available_width - used_values.margin_left.to_double() - used_values.margin_right.to_double() - used_values.padding_left.to_double() - used_values.padding_right.to_double() - used_values.border_left.to_double() - used_values.border_right.to_double()
					return clamp_to_max_dimension_value(CSSPixels.nearest_value_for(resolved))
				}
			}
		}
		return none
	}

	if !size.is_length() && !size.is_percentage() && !size.is_calculated() {
		return none
	}
	if size.contains_percentage() && !containing_block_has_definite_size {
		return none
	}
	mut needs_metrics := definite_size_needs_node_metrics(size)
	if !needs_metrics && computed.box_sizing() != .content_box {
		start_padding := computed.size_value(if width { .padding_left } else { .padding_top })
		end_padding := computed.size_value(if width { .padding_right } else { .padding_bottom })
		needs_metrics = definite_size_needs_node_metrics(start_padding)
			|| definite_size_needs_node_metrics(end_padding)
	}
	mut context := css.LengthResolutionContext{}
	if needs_metrics {
		context = css.LengthResolutionContext.for_document(node.document())
		font_size := CSSPixels.nearest_value_for(computed.resolved_font_size_px())
		font_metrics := layout_font_metrics_for_node(node)
		context.font_metrics.font_size = font_size
		context.font_metrics.x_height = CSSPixels.nearest_value_for(f64(font_metrics.x_height))
		context.font_metrics.cap_height = font_size.scaled(0.75)
		context.font_metrics.zero_advance = CSSPixels.nearest_value_for(f64(font_metrics.advance_of_ascii_zero))
		context.font_metrics.line_height = computed.line_height()
	}
	reference_value := if containing_block := containing_block_used_values {
		if width { containing_block.content_width() } else { containing_block.content_height() }
	} else {
		CSSPixels.new(0)
	}
	resolved := if size.is_calculated() {
		length := size.calculated().resolve_length(css.CalculationResolutionContext{
			percentage_basis:css.Length.make_css_px(reference_value)
			length_resolution_context:context
		}) or { return none }
		css_px(length.to_px_without_rounding(context))
	} else { size.to_px(context, reference_value) }
	return clamp_to_max_dimension_value(adjust_size_for_box_sizing(computed, size, resolved, width, containing_block_used_values, context))
}

fn adjust_size_for_box_sizing(computed &css.ComputedProperties, computed_size css.Size, unadjusted CSSPixels, width bool, containing_block_used_values ?&UsedValues, context css.LengthResolutionContext) CSSPixels {
	if computed.box_sizing() == .content_box || computed_size.is_auto() {
		return unadjusted
	}
	containing_block_width := if containing_block := containing_block_used_values {
		containing_block.content_width()
	} else {
		CSSPixels.new(0)
	}
	mut border_and_padding := CSSPixels.new(0)
	if width {
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .border_left_width, containing_block_width, context, true))
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .padding_left, containing_block_width, context, false))
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .border_right_width, containing_block_width, context, true))
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .padding_right, containing_block_width, context, false))
	} else {
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .border_top_width, containing_block_width, context, true))
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .padding_top, containing_block_width, context, false))
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .border_bottom_width, containing_block_width, context, true))
		border_and_padding = border_and_padding.plus(resolve_computed_edge(computed, .padding_bottom, containing_block_width, context, false))
	}
	return unadjusted.minus(border_and_padding)
}

fn resolve_computed_edge(computed &css.ComputedProperties, property_id css.PropertyID, containing_block_width CSSPixels, context css.LengthResolutionContext, is_border bool) CSSPixels {
	if is_border {
		values := unsafe { &css.ComputedValues(computed) }
		return values.border_data(property_id).width
	}
	size := computed.size_value(property_id)
	if !size.is_length() && !size.is_percentage() && !size.is_calculated() {
		return CSSPixels.new(0)
	}
	return size.to_px(context, containing_block_width)
}

// --- Content size ---
pub fn (u &UsedValues) content_width() CSSPixels {
	return u.content_width_
}

pub fn (u &UsedValues) content_height() CSSPixels {
	return u.content_height_
}

pub fn (mut u UsedValues) set_content_width(width CSSPixels) {
	u.content_width_ = if width.raw_value() < 0 {
		CSSPixels.new(0)
	} else {
		clamp_to_max_dimension_value(width)
	}
	u.has_definite_width_ = true
}

pub fn (mut u UsedValues) set_content_height(height CSSPixels) {
	u.content_height_ = if height.raw_value() < 0 {
		CSSPixels.new(0)
	} else {
		clamp_to_max_dimension_value(height)
	}
}

pub fn (u &UsedValues) content_size() css.CSSPixelSize {
	return css.CSSPixelSize.from_values(u.content_width_.to_double(), u.content_height_.to_double())
}

pub fn (mut u UsedValues) set_indefinite_content_width() {
	u.has_definite_width_ = false
}

pub fn (mut u UsedValues) set_indefinite_content_height() {
	u.has_definite_height_ = false
}

pub fn (mut u UsedValues) set_has_definite_width(has_definite_width bool) {
	u.has_definite_width_ = has_definite_width
}

pub fn (mut u UsedValues) set_has_definite_height(has_definite_height bool) {
	u.has_definite_height_ = has_definite_height
}

// A size is definite only if flagged AND not under a min-/max-content constraint.
pub fn (u &UsedValues) has_definite_width() bool {
	return u.has_definite_width_ && u.width_constraint == .none
}

pub fn (u &UsedValues) has_definite_height() bool {
	return u.has_definite_height_ && u.height_constraint == .none
}

fn (u &UsedValues) available_width_inside() AvailableSize {
	return match u.width_constraint {
		.min_content {
			AvailableSize.make_min_content()
		}
		.max_content {
			AvailableSize.make_max_content()
		}
		.none {
			if u.has_definite_width() {
				AvailableSize.make_definite(u.content_width_)
			} else {
				AvailableSize.make_indefinite()
			}
		}
	}
}

fn (u &UsedValues) available_height_inside() AvailableSize {
	return match u.height_constraint {
		.min_content {
			AvailableSize.make_min_content()
		}
		.max_content {
			AvailableSize.make_max_content()
		}
		.none {
			if u.has_definite_height() {
				AvailableSize.make_definite(u.content_height_)
			} else {
				AvailableSize.make_indefinite()
			}
		}
	}
}

pub fn (u &UsedValues) available_inner_space_or_constraints_from(outer_space AvailableSpace) AvailableSpace {
	mut width := u.available_width_inside()
	mut height := u.available_height_inside()
	if width.is_indefinite() && outer_space.width.is_intrinsic_sizing_constraint() {
		width = outer_space.width
	}
	if height.is_indefinite() && outer_space.height.is_intrinsic_sizing_constraint() {
		height = outer_space.height
	}
	return AvailableSpace.new(width, height)
}

// --- Offset ---
pub fn (mut u UsedValues) set_content_offset(new_offset css.CSSPixelPoint) {
	u.offset = new_offset
}

pub fn (mut u UsedValues) set_content_x(x CSSPixels) {
	u.offset = css.CSSPixelPoint.from_values(x.to_double(), u.offset.y().to_double())
}

pub fn (mut u UsedValues) set_content_y(y CSSPixels) {
	u.offset = css.CSSPixelPoint.from_values(u.offset.x().to_double(), y.to_double())
}

// Offset from the viewport's top-left to this box's content area (sum of offsets up the containing-block chain).
pub fn (u &UsedValues) cumulative_offset() css.CSSPixelPoint {
	if u.containing_block_used_values_ == none { return u.offset }
	mut cursor := unsafe { u }
	mut x, mut y := i64(0), i64(0)
	mut extent_x, mut extent_y := i64(0), i64(0)
	for {
		dx, dy := i64(cursor.offset.x().raw_value()), i64(cursor.offset.y().raw_value())
		x += dx
		y += dy
		extent_x += if dx < 0 { -dx } else { dx }
		extent_y += if dy < 0 { -dy } else { dy }
		if parent := cursor.containing_block_used_values_ {
			cursor = parent
		} else { break }
	}
	// This conservative bound proves that no intermediate addition can
	// saturate, regardless of traversal order. Keep exact root-to-leaf
	// saturation for large mixed-sign chains; saturation is not associative.
	limit := i64(css.CSSPixels.max().raw_value())
	if extent_x <= limit && extent_y <= limit {
		return css.CSSPixelPoint.new(CSSPixels.from_raw(int(x)), CSSPixels.from_raw(int(y)))
	}
	return cumulative_offset_with_saturation(u)
}

fn cumulative_offset_with_saturation(u &UsedValues) css.CSSPixelPoint {
	if containing_block := u.containing_block_used_values_ {
		return css_pixel_point_add(cumulative_offset_with_saturation(containing_block), u.offset)
	}
	return u.offset
}

pub fn (mut u UsedValues) set_static_position_rect(position StaticPositionRect) {
	mut rare := u.ensure_rare_data()
	rare.static_position_rect_ = position
}

pub fn (mut u UsedValues) set_inline_end_static_position_rect(position StaticPositionRect) {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	if u.inline_end_snapshot_arena_ != unsafe { nil } {
		mut arena := u.inline_end_snapshot_arena_
		u.inline_end_static_position_snapshot_ = arena.allocate_inline_end_snapshot(position)
	} else {
		u.inline_end_static_position_snapshot_ = &StaticPositionRect{
			...position
		}
	}
}

pub fn (u &UsedValues) inline_end_static_position_rect() ?StaticPositionRect {
	if u.inline_end_static_position_snapshot_ == unsafe { nil } { return none }
	return *u.inline_end_static_position_snapshot_
}

pub fn (mut u UsedValues) set_abspos_containing_block_rect(rect css.CSSPixelRect) {
	mut rare := u.ensure_rare_data()
	rare.abspos_containing_block_rect_ = rect
}

pub fn (u &UsedValues) abspos_containing_block_rect() ?css.CSSPixelRect {
	rare := u.rare_ or { return none }
	return rare.abspos_containing_block_rect_
}

pub fn (u &UsedValues) static_position() css.CSSPixelPoint {
	rare := u.rare_ or { return css.CSSPixelPoint{} }
	position := rare.static_position_rect_ or { return css.CSSPixelPoint{} }
	return position.aligned_position_for_box_with_size(css.CSSPixelSize.new(u.margin_box_width(), u.margin_box_height()))
}

pub fn (u &UsedValues) static_position_rect() ?StaticPositionRect {
	rare := u.rare_ or { return none }
	return rare.static_position_rect_
}

fn (u &UsedValues) svg_geometry() ?&UsedValuesSvgGeometry {
	rare := u.rare_ or { return none }
	return rare.svg_geometry_
}

fn (mut u UsedValues) ensure_svg_geometry() &UsedValuesSvgGeometry {
	mut retained := retain_geometry_allocations()
	defer { retained.finish() }
	mut rare := u.ensure_rare_data()
	if geometry := rare.svg_geometry_ { return geometry }
	geometry := &UsedValuesSvgGeometry{}
	rare.svg_geometry_ = geometry
	return geometry
}

// SVGGraphicsPaintable::ComputedTransforms and the path materialized by
// SVGFormattingContext. Painting consumes the same state instead of reparsing
// geometry independently.
pub fn (mut u UsedValues) set_computed_svg_path(path svg.Path) {
	mut geometry := u.ensure_svg_geometry()
	geometry.path = path
	geometry.path_is_document_owned = false
}

fn (mut u UsedValues) set_cached_svg_path(cached &CachedSVGPathGeometry) {
	mut geometry := u.ensure_svg_geometry()
	geometry.path = cached.path
	geometry.path_is_document_owned = cached.has_stable_storage
}

pub fn (u &UsedValues) computed_svg_path() ?svg.Path {
	geometry := u.svg_geometry() or { return none }
	return geometry.path
}

// Where SVGFormattingContext placed a text element's own text, in its user
// space, so painting can draw the glyphs instead of their outline path.
pub fn (mut u UsedValues) set_svg_text_paint_origin(origin SVGTextPaintOrigin) {
	mut geometry := u.ensure_svg_geometry()
	geometry.text_paint_origin = origin
}

pub fn (u &UsedValues) svg_text_paint_origin() ?SVGTextPaintOrigin {
	geometry := u.svg_geometry() or { return none }
	return geometry.text_paint_origin
}

pub fn (mut u UsedValues) set_computed_svg_transforms(viewbox_transform svg.AffineTransform, local_transform svg.AffineTransform, svg_transform svg.AffineTransform) {
	mut geometry := u.ensure_svg_geometry()
	geometry.has_transforms = true
	geometry.viewbox_transform = viewbox_transform
	geometry.local_transform = local_transform
	geometry.transform = svg_transform
}

pub fn (u &UsedValues) has_computed_svg_transforms() bool {
	geometry := u.svg_geometry() or { return false }
	return geometry.has_transforms
}

pub fn (u &UsedValues) svg_viewbox_transform() svg.AffineTransform {
	geometry := u.svg_geometry() or { return svg.AffineTransform{} }
	return geometry.viewbox_transform
}

pub fn (u &UsedValues) svg_local_transform() svg.AffineTransform {
	geometry := u.svg_geometry() or { return svg.AffineTransform{} }
	return geometry.local_transform
}

pub fn (u &UsedValues) svg_transform() svg.AffineTransform {
	geometry := u.svg_geometry() or { return svg.AffineTransform{} }
	return geometry.transform
}

pub fn (mut u UsedValues) set_svg_viewport_transform(transform svg.AffineTransform) {
	mut geometry := u.ensure_svg_geometry()
	geometry.viewport_transform = transform
}

pub fn (u &UsedValues) svg_viewport_transform() ?svg.AffineTransform {
	geometry := u.svg_geometry() or { return none }
	return geometry.viewport_transform
}

pub fn (mut u UsedValues) set_svg_rendering_disabled(disabled bool) {
	if u.svg_rendering_disabled() == disabled { return }
	mut geometry := u.ensure_svg_geometry()
	geometry.rendering_disabled = disabled
}

pub fn (u &UsedValues) svg_rendering_disabled() bool {
	geometry := u.svg_geometry() or { return false }
	return geometry.rendering_disabled
}

// --- Margin box (margin + border + padding + content) ---
fn collapsed_border_part_after_line(width CSSPixels) CSSPixels {
	if width.raw_value() <= 0 {
		return CSSPixels.new(0)
	}
	return css.css_pixels_floor(width.divided_by_float(2.0))
}

fn collapsed_border_part_before_line(width CSSPixels) CSSPixels {
	if width.raw_value() <= 0 {
		return CSSPixels.new(0)
	}
	return width.minus(collapsed_border_part_after_line(width))
}

// Blink divides each winning collapsed border in LayoutUnit precision on
// both sides. LibWeb gives the whole-pixel remainder to the preceding side.
fn (u &UsedValues) uses_fractional_collapsed_border_shares() bool {
	return u.node_ != unsafe { nil }
		&& unsafe { &Node(u.node_) }.document().font_rendering_policy() == .chromium
}

fn (u &UsedValues) collapsed_border_part_after_line(width CSSPixels) CSSPixels {
	if u.uses_fractional_collapsed_border_shares() {
		return CSSPixels.from_raw(width.raw_value() / 2)
	}
	return collapsed_border_part_after_line(width)
}

fn (u &UsedValues) collapsed_border_part_before_line(width CSSPixels) CSSPixels {
	if u.uses_fractional_collapsed_border_shares() {
		return CSSPixels.from_raw(width.raw_value() / 2)
	}
	return collapsed_border_part_before_line(width)
}

fn (u &UsedValues) collapsed_border_share(width CSSPixels, start_edge bool) CSSPixels {
	return if start_edge != u.is_collapsed_borders_table_box() {
		u.collapsed_border_part_after_line(width)
	} else {
		u.collapsed_border_part_before_line(width)
	}
}

fn (u &UsedValues) border_left_collapsed() CSSPixels {
	return if u.use_collapsing_borders_model() {
		u.collapsed_border_share(u.border_left, true)
	} else {
		u.border_left
	}
}

fn (u &UsedValues) border_right_collapsed() CSSPixels {
	return if u.use_collapsing_borders_model() {
		u.collapsed_border_share(u.border_right, false)
	} else {
		u.border_right
	}
}

fn (u &UsedValues) border_top_collapsed() CSSPixels {
	return if u.use_collapsing_borders_model() {
		u.collapsed_border_share(u.border_top, true)
	} else {
		u.border_top
	}
}

fn (u &UsedValues) border_bottom_collapsed() CSSPixels {
	return if u.use_collapsing_borders_model() {
		u.collapsed_border_share(u.border_bottom, false)
	} else {
		u.border_bottom
	}
}

pub fn (u &UsedValues) margin_box_left() CSSPixels {
	return css_pixels_sum3(u.margin_left, u.border_left_collapsed(), u.padding_left)
}

pub fn (u &UsedValues) margin_box_right() CSSPixels {
	return css_pixels_sum3(u.margin_right, u.border_right_collapsed(), u.padding_right)
}

pub fn (u &UsedValues) margin_box_top() CSSPixels {
	return css_pixels_sum3(u.margin_top, u.border_top_collapsed(), u.padding_top)
}

pub fn (u &UsedValues) margin_box_bottom() CSSPixels {
	return css_pixels_sum3(u.margin_bottom, u.border_bottom_collapsed(), u.padding_bottom)
}

pub fn (u &UsedValues) margin_box_width() CSSPixels {
	return css_pixels_sum3(u.margin_box_left(), u.content_width_, u.margin_box_right())
}

pub fn (u &UsedValues) margin_box_height() CSSPixels {
	return css_pixels_sum3(u.margin_box_top(), u.content_height_, u.margin_box_bottom())
}

// --- Border box (border + padding + content) ---
pub fn (u &UsedValues) border_box_left() CSSPixels {
	return css_pixels_sum2(u.border_left_collapsed(), u.padding_left)
}

pub fn (u &UsedValues) border_box_right() CSSPixels {
	return css_pixels_sum2(u.border_right_collapsed(), u.padding_right)
}

pub fn (u &UsedValues) border_box_top() CSSPixels {
	return css_pixels_sum2(u.border_top_collapsed(), u.padding_top)
}

pub fn (u &UsedValues) border_box_bottom() CSSPixels {
	return css_pixels_sum2(u.border_bottom_collapsed(), u.padding_bottom)
}

pub fn (u &UsedValues) border_box_width() CSSPixels {
	return css_pixels_sum3(u.border_box_left(), u.content_width_, u.border_box_right())
}

pub fn (u &UsedValues) border_box_height() CSSPixels {
	return css_pixels_sum3(u.border_box_top(), u.content_height_, u.border_box_bottom())
}

pub fn (u &UsedValues) padding_box_width() CSSPixels {
	return css_pixels_sum3(u.padding_left, u.content_width_, u.padding_right)
}

pub fn (u &UsedValues) padding_box_height() CSSPixels {
	return css_pixels_sum3(u.padding_top, u.content_height_, u.padding_bottom)
}

// --- LayoutState ---

// Sparse, index-based two-level page table from LayoutState.h. Layout state is
// rebuilt on each pass, so pages are allocated only on the first write while
// lookup remains O(1) without hashing.
const layout_state_page_bits = u32(4)
const layout_state_page_size = u32(1) << layout_state_page_bits
const layout_state_page_mask = layout_state_page_size - 1

// Intrinsic probes return scalar dimensions, not their geometry records. Pool
// those records in stable chunks and release the chunks at the probe boundary.
// The chunks remain scanned while live: line boxes and rare data still belong
// to the ordinary V heap and can also be shared with the source layout state.
const measurement_arena_chunk_size = 16
const measurement_chunk_pool_capacity = 64
const inline_end_snapshot_chunk_size = 64

// Published positions contain only scalar geometry. Measurement snapshots can
// be released with their probe; retained positions use ordinary GC ownership.
@[heap]
struct InlineEndSnapshotChunk {
mut:
	values [inline_end_snapshot_chunk_size]StaticPositionRect
	used int
}

$if gcboehm ? {
	#include "@DIR/../platform/boehm_gc.h"

	fn C.GC_free(voidptr)
}

fn free_measurement_allocation(pointer voidptr) {
	if pointer == unsafe { nil } { return }
	$if gcboehm ? {
		C.GC_free(pointer)
	} $else {
		unsafe { free(pointer) }
	}
}

@[heap]
struct MeasurementUsedValuesChunk {
mut:
	values [measurement_arena_chunk_size]UsedValues
	used   int
}

@[heap]
struct MeasurementUsedValuesArena {
mut:
	chunks []&MeasurementUsedValuesChunk
	inline_end_snapshots []&InlineEndSnapshotChunk
	chunk_pool_ &MeasurementUsedValuesChunkPool = unsafe { nil }
	pool_lease_active_ bool
}

// Only inactive, fully cleared chunks can enter this bounded free list. Each
// nested intrinsic probe keeps its own active arena until its scalar result
// has been consumed. The document layout closes the pool before publication.
@[heap]
struct MeasurementUsedValuesChunkPool {
mut:
	chunks []&MeasurementUsedValuesChunk
	active_arenas int
	closed bool
	scratch_metadata_ &platform.Arena = unsafe { nil }
	measurement_cache_arena_ &platform.Arena = unsafe { nil }
	scratch_slots_ []&MeasurementScratchSlot
	scratch_depth_ int
	scratch_enabled_ bool
	intrinsic_seed_order_ &LayoutTreeOrder = unsafe { nil }
	intrinsic_seed_stamps_ []u32
	intrinsic_seed_epoch_ u32
	intrinsic_seed_tree_revision_ u64
	intrinsic_seed_paths_ map[u32][]&NodeWithStyle
	intrinsic_seed_path_cost_ int
	svg_paths_ map[string]&CachedSVGPathGeometry
	inline_measurements_ map[u64][]&InlineMeasurementLayout
	previous_inline_measurements_ map[u64]&RetainedInlineLayout
	grid_measurements_ map[u64][]&GridMeasurementLayout
	grid_measurement_rejections_ map[u64]bool
	flex_measurements_ map[u64][]&FlexMeasurementLayout
	flex_measurement_rejections_ map[u64]bool
	grid_track_resolutions_ map[u64][]&GridTrackResolutionCache
	opacity_measurement_seen_ map[u64]bool
	absolute_measurement_seen_ map[u64]bool
	// Whether each container's recorded measurements were reused in this pass
	// (measurement_backoff.v), and the document's history across passes.
	measurement_usage_ map[i64]bool
	backoff_ &RetainedBlockBackoffTable = unsafe { nil }
}

fn (mut pool MeasurementUsedValuesChunkPool) take() &MeasurementUsedValuesChunk {
	if !pool.closed && pool.chunks.len > 0 {
		return pool.chunks.pop()
	}
	return unsafe { &MeasurementUsedValuesChunk(vcalloc(int(sizeof(MeasurementUsedValuesChunk)))) }
}

fn (mut pool MeasurementUsedValuesChunkPool) put(chunk &MeasurementUsedValuesChunk) {
	if pool.closed || pool.chunks.len >= measurement_chunk_pool_capacity {
		free_measurement_allocation(chunk)
		return
	}
	// This is the same zeroed, scanned storage as vcalloc on first allocation.
	// Clear every stale GC edge before keeping the inactive chunk in the pool;
	// allocate() constructs each UsedValues record again before exposing it.
	unsafe { C.memset(chunk, 0, uint(sizeof(MeasurementUsedValuesChunk))) }
	pool.chunks << chunk
}

fn (mut pool MeasurementUsedValuesChunkPool) release() {
	assert pool.active_arenas == 0
	pool.settle_measurement_backoff()
	pool.release_scratch()
	pool.closed = true
	// In preallocated document layout the vector belongs to the enclosing
	// geometry workspace, which has already retired at this boundary.
	$if !prealloc { unsafe { pool.intrinsic_seed_stamps_.free() } }
	pool.intrinsic_seed_stamps_ = []u32{}
	pool.intrinsic_seed_order_ = unsafe { nil }
	pool.intrinsic_seed_paths_ = map[u32][]&NodeWithStyle{}
	pool.svg_paths_ = map[string]&CachedSVGPathGeometry{}
	pool.inline_measurements_ = map[u64][]&InlineMeasurementLayout{}
	pool.previous_inline_measurements_ = map[u64]&RetainedInlineLayout{}
	pool.grid_measurements_ = map[u64][]&GridMeasurementLayout{}
	pool.grid_measurement_rejections_ = map[u64]bool{}
	pool.flex_measurements_ = map[u64][]&FlexMeasurementLayout{}
	pool.flex_measurement_rejections_ = map[u64]bool{}
	pool.grid_track_resolutions_ = map[u64][]&GridTrackResolutionCache{}
	pool.opacity_measurement_seen_ = map[u64]bool{}
	pool.absolute_measurement_seen_ = map[u64]bool{}
	if pool.measurement_cache_arena_ != unsafe { nil } {
		pool.measurement_cache_arena_.reset()
		pool.measurement_cache_arena_.release()
		pool.measurement_cache_arena_ = unsafe { nil }
	}
	for chunk in pool.chunks {
		free_measurement_allocation(chunk)
	}
	unsafe { pool.chunks.free() }
	pool.chunks = []&MeasurementUsedValuesChunk{}
}

fn (mut arena MeasurementUsedValuesArena) begin_pool_lease() {
	if arena.chunk_pool_ == unsafe { nil } || arena.pool_lease_active_ { return }
	mut pool := arena.chunk_pool_
	if pool.closed { return }
	pool.active_arenas++
	arena.pool_lease_active_ = true
}

// Committed geometry needs stable slots like intrinsic probes. The native
// publisher owns these chunks for one layout pass. General layout callers
// keep their snapshots under the ambient allocator's lifetime.
@[heap]
struct RetainedUsedValuesArena {
mut:
	storage MeasurementUsedValuesArena
}

fn (mut arena MeasurementUsedValuesArena) allocate() &UsedValues {
	mut value := arena.allocate_slot()
	unsafe { *value = UsedValues{inline_end_snapshot_arena_: arena} }
	return value
}

fn (mut arena MeasurementUsedValuesArena) allocate_populated(source &UsedValues) &UsedValues {
	mut value := arena.allocate_slot()
	unsafe { *value = UsedValues{
		node_: source.node_
		content_width_: source.content_width_
		content_height_: source.content_height_
		has_definite_width_: source.has_definite_width_
		has_definite_height_: source.has_definite_height_
		width_constraint: source.width_constraint
		height_constraint: source.height_constraint
		offset: source.offset
		margin_left: source.margin_left
		margin_right: source.margin_right
		margin_top: source.margin_top
		margin_bottom: source.margin_bottom
		border_left: source.border_left
		border_right: source.border_right
		border_top: source.border_top
		border_bottom: source.border_bottom
		padding_left: source.padding_left
		padding_right: source.padding_right
		padding_top: source.padding_top
		padding_bottom: source.padding_bottom
		inset_left: source.inset_left
		inset_right: source.inset_right
		inset_top: source.inset_top
		inset_bottom: source.inset_bottom
		inline_end_snapshot_arena_: arena
	} }
	return value
}

// Both callers immediately initialize the selected slot before publishing it.
fn (mut arena MeasurementUsedValuesArena) allocate_slot() &UsedValues {
	mut chunk := if arena.chunks.len == 0
		|| arena.chunks.last().used == measurement_arena_chunk_size {
		// Keep unused slots zeroed and scanned, then construct each record on
		// first use below. A normal struct literal eagerly constructs all sixteen
		// records before copying them into the chunk, including their array and
		// optional defaults, which would be overwritten when the slot is used.
		new_chunk := if arena.chunk_pool_ != unsafe { nil } {
			arena.begin_pool_lease()
			arena.chunk_pool_.take()
		} else {
			unsafe { &MeasurementUsedValuesChunk(vcalloc(int(sizeof(MeasurementUsedValuesChunk)))) }
		}
		arena.chunks << new_chunk
		new_chunk
	} else {
		arena.chunks.last()
	}
	index := chunk.used
	chunk.used++
	return unsafe { &chunk.values[index] }
}

fn (mut arena MeasurementUsedValuesArena) allocate_inline_end_snapshot(position StaticPositionRect) &StaticPositionRect {
	mut chunk := if arena.inline_end_snapshots.len == 0
		|| arena.inline_end_snapshots.last().used == inline_end_snapshot_chunk_size {
		new_chunk := unsafe { &InlineEndSnapshotChunk(vcalloc(int(sizeof(InlineEndSnapshotChunk)))) }
		arena.inline_end_snapshots << new_chunk
		new_chunk
	} else {
		arena.inline_end_snapshots.last()
	}
	index := chunk.used
	chunk.used++
	chunk.values[index] = position
	return unsafe { &chunk.values[index] }
}

fn (mut arena MeasurementUsedValuesArena) release() {
	for chunk in arena.inline_end_snapshots {
		free_measurement_allocation(chunk)
	}
	unsafe { arena.inline_end_snapshots.free() }
	arena.inline_end_snapshots = []&InlineEndSnapshotChunk{}
	for chunk in arena.chunks {
		if arena.chunk_pool_ != unsafe { nil } {
			arena.chunk_pool_.put(chunk)
		} else {
			free_measurement_allocation(chunk)
		}
	}
	unsafe { arena.chunks.free() }
	arena.chunks = []&MeasurementUsedValuesChunk{}
	if arena.pool_lease_active_ {
		arena.chunk_pool_.active_arenas--
		arena.pool_lease_active_ = false
	}
}

@[heap]
struct UsedValuesPage {
mut:
	// A missing entry is a null pointer. Keeping the slots in the page avoids
	// a second allocation and the much larger optional-pointer records.
	// voidptr also avoids the compatibility compiler's invalid C assignment
	// when constructing a heap record containing a fixed reference array.
	entries [layout_state_page_size]voidptr
}

fn UsedValuesPage.new() &UsedValuesPage {
	return &UsedValuesPage{}
}

const retain_scalar_measurement_pages = os.getenv('VOX_RETAIN_SCALAR_MEASUREMENT_PAGES') == '1'

@[heap]
struct UsedValuesPagedStore {
mut:
	pages []&UsedValuesPage
	measurement_arena ?&MeasurementUsedValuesArena
	retained_arena &RetainedUsedValuesArena = unsafe { nil }
	layout_pass_arena &platform.Arena = unsafe { nil }
}

fn (mut store UsedValuesPagedStore) ensure_capacity(count u32) {
	required_page_count := int((count + layout_state_page_size - 1) >> layout_state_page_bits)
	old_length := store.pages.len
	if required_page_count <= old_length {
		return
	}
	mut allocations := enter_layout_pass_allocations(store.layout_pass_arena)
	defer { allocations.finish() }
	// grow_len leaves the new slots uninitialized. Fill them before exposing
	// the directory to a lookup, allocation, or traversal.
	added := required_page_count - old_length
	unsafe { store.pages.grow_len(added) }
	// A probe for a late table cell can have thousands of empty directory
	// slots before its first local page. Clear only the newly exposed tail.
	if retain_scalar_measurement_pages {
		for index in old_length .. required_page_count {
			store.pages[index] = unsafe { &UsedValuesPage(nil) }
		}
	} else {
		unsafe {
			vmemset(&voidptr(store.pages.data) + old_length, 0, added * int(sizeof(voidptr)))
		}
	}
}

fn (store &UsedValuesPagedStore) get(index u32) ?&UsedValues {
	value := store.find(index)
	if value == unsafe { nil } {
		return none
	}
	return value
}

// Internal hits only need a nullable pointer. Materialize the optional at
// the get() boundary for callers that expose absence as an optional value.
fn (store &UsedValuesPagedStore) find(index u32) &UsedValues {
	page_index := int(index >> layout_state_page_bits)
	if page_index >= store.pages.len {
		return unsafe { nil }
	}
	page := store.pages[page_index]
	if page == unsafe { nil } {
		return unsafe { nil }
	}
	entry := page.entries[int(index & layout_state_page_mask)]
	return unsafe { &UsedValues(entry) }
}

fn (mut store UsedValuesPagedStore) allocate(index u32) &UsedValues {
	return store.allocate_with_source(index, unsafe { nil })
}

fn (mut store UsedValuesPagedStore) allocate_with_source(index u32, source &UsedValues) &UsedValues {
	page_index := int(index >> layout_state_page_bits)
	if page_index >= store.pages.len {
		store.ensure_capacity(index + 1)
	}
	mut allocations := enter_layout_pass_allocations(store.layout_pass_arena)
	defer { allocations.finish() }
	mut page := store.pages[page_index]
	if page == unsafe { nil } {
		page = UsedValuesPage.new()
		store.pages[page_index] = page
	}
	entry := if mut arena := store.measurement_arena {
		if source == unsafe { nil } { arena.allocate() } else { arena.allocate_populated(source) }
	} else {
		if store.retained_arena == unsafe { nil } {
			store.retained_arena = &RetainedUsedValuesArena{}
		}
		mut retained := if source == unsafe { nil } {
			store.retained_arena.storage.allocate()
		} else {
			store.retained_arena.storage.allocate_populated(source)
		}
		// Retained snapshots can outlive this slot. Store their inline-end
		// positions independently of the slot chunks.
		retained.inline_end_snapshot_arena_ = unsafe { nil }
		retained
	}
	page.entries[int(index & layout_state_page_mask)] = voidptr(entry)
	return entry
}

fn (store &UsedValuesPagedStore) for_each(callback fn (&UsedValues)) {
	for page in store.pages {
		if page == unsafe { nil } {
			continue
		}
		for entry in page.entries {
			if entry == unsafe { nil } {
				continue
			}
			callback(unsafe { &UsedValues(entry) })
		}
	}
}

// Optional per-state indexes stay absent during ordinary block/inline layout
// and intrinsic probes. Each index owns its mutable map once first written.
@[heap]
struct LayoutStateSubgridStorage {
mut:
	values map[u32]GridSubgridNodeData
}

@[heap]
struct LayoutStateHeightDependencyStorage {
mut:
	values map[u32]bool
}

@[heap]
pub struct LayoutState {
mut:
	absolute_layout_status map[voidptr]u8
pub mut:
	used_values_store UsedValuesPagedStore
	subtree_root      ?&NodeWithStyle
mut:
	subgrid_storage_ &LayoutStateSubgridStorage = unsafe { nil }
	height_dependency_storage_ &LayoutStateHeightDependencyStorage = unsafe { nil }
	measurement_chunk_pool_ &MeasurementUsedValuesChunkPool = unsafe { nil }
	block_layouts_ map[u64]&RetainedBlockLayout
	previous_block_layouts_ map[u64]&RetainedBlockLayout
	block_snapshot_storage_ &platform.RetainedArena = unsafe { nil }
	block_snapshot_dependencies_ []&platform.RetainedArena
	block_layout_rejections_ map[u64]bool
	block_layout_backoff_ &RetainedBlockBackoffTable = unsafe { nil }
	// The committed state of the previous document pass, while this pass runs
	// (line_box_equality.v). Cleared before publication.
	previous_state_ &LayoutState = unsafe { nil }
	block_paint_owners_ map[u64]&RetainedBlockLayout
	inline_layouts_ map[u64]&RetainedInlineLayout
	previous_inline_layouts_ map[u64]&RetainedInlineLayout
	retired_visual_line_geometry_ map[u64]VisualLineGeometry
	paint_coordinates_ &PaintCoordinateSession = unsafe { nil }
	measurement_scratch_ MeasurementScratchScope
	// Text-control relayout (text_control_relayout.v): the final inner layout
	// of each text control, this committed pass's inputs, and the invalidations
	// recorded against it until the next pass.
	text_control_layouts_ map[u32]TextControlInnerLayout
	committed_pass_ CommittedLayoutPass
	dirty_text_controls_ []&Node
	general_layout_invalidation_ bool
	// Incremental relayout (incremental_layout.v): the committed inner layout
	// of each box that can bound a relayout, each replaced box's natural size,
	// and the layout invalidations recorded against this pass.
	relayout_records_ map[u32]RelayoutRecord
	replaced_sizes_ map[u32]ReplacedSizeEntry
	layout_invalidation_origins_ []&Node
	layout_invalidation_unbounded_ bool
	resolved_anchor_positions_ bool
	// Each box this pass positioned or sized against an anchor, with its
	// ancestors (incremental_layout.v keeps them out of subtree reuse), the
	// anchored boxes in the order they were positioned, and whether an
	// anchor lay inside an anchored box.
	anchor_dependent_boxes_ map[u64]u8
	anchored_boxes_ []&Node
	anchor_inside_anchored_box_ bool
	// During an incremental pass's positioning, the layout indices of the
	// relayout roots' descendants (a map[u32]bool); every other box is final.
	incremental_relaid_indices_ voidptr
	// The committed state whose clean subtrees this pass may reuse, and how
	// each independent formatting context of this pass was laid out.
	subtree_reuse_source_ &LayoutState = unsafe { nil }
	subtree_font_generation_ u64
	subtree_layout_decisions_ map[u64]SubtreeLayoutDecision
	// The document tree order whose layout indexes key this pass's values.
	layout_tree_order_ voidptr
	// measurement_subtree_reuse.v: the first committed inner layout of each
	// box this pass laid out again with other inputs, the serial of this pass,
	// and, in a measurement, the committed state it may restore from.
	first_relayout_records_ map[u32]RelayoutRecord
	pass_serial_ u64
	measurement_reuse_source_ &LayoutState = unsafe { nil }
	// automatic_height_answer.v: the box, used width and automatic content
	// height of the last inner layout that ran without any height.
	automatic_height_answer_node_  voidptr
	automatic_height_answer_width_ CSSPixels
	automatic_height_answer_       CSSPixels
	// first_call_answer.v: the column flex item whose automatic-height call
	// may be answered, and the item answered without laying out its subtree.
	first_call_answer_candidate_ voidptr
	first_call_answered_box_     voidptr
}

pub fn LayoutState.new() &LayoutState {
	return &LayoutState{}
}

pub fn LayoutState.new_for_subtree(subtree_root &NodeWithStyle) &LayoutState {
	return &LayoutState{
		subtree_root: subtree_root
		used_values_store: UsedValuesPagedStore{
			measurement_arena: &MeasurementUsedValuesArena{}
		}
	}
}

// Document geometry opts into a pool scoped to this single layout pass.
fn (mut state LayoutState) enable_measurement_chunk_pool() {
	assert state.used_values_store.measurement_arena == none
	assert state.measurement_chunk_pool_ == unsafe { nil }
	state.measurement_chunk_pool_ = &MeasurementUsedValuesChunkPool{
		backoff_: state.block_layout_backoff_
		previous_inline_measurements_: unsafe { state.previous_inline_layouts_ }
	}
}

fn (mut state LayoutState) release_measurement_chunk_pool() {
	if state.measurement_chunk_pool_ == unsafe { nil } { return }
	state.measurement_chunk_pool_.release()
	state.measurement_chunk_pool_ = unsafe { nil }
}

fn (mut source LayoutState) new_measurement_for_subtree(subtree_root &NodeWithStyle) &LayoutState {
	mut scratch := MeasurementScratchScope{}
	mut chunk_pool := source.measurement_chunk_pool_
	$if prealloc {
		if chunk_pool != unsafe { nil } && chunk_pool.scratch_enabled_ {
			scratch = chunk_pool.enter_scratch()
			// Whole-probe storage replaces the separate record-chunk free list.
			chunk_pool = unsafe { nil }
		}
	}
	return &LayoutState{
		measurement_scratch_: scratch
		subtree_root: subtree_root
		subtree_font_generation_: source.subtree_font_generation_
		measurement_reuse_source_: if source.subtree_root == none {
			source.subtree_reuse_source_
		} else {
			source.measurement_reuse_source_
		}
		pass_serial_: source.pass_serial_
		measurement_chunk_pool_: source.measurement_chunk_pool_
		used_values_store: UsedValuesPagedStore{
			measurement_arena: &MeasurementUsedValuesArena{
				chunk_pool_: chunk_pool
			}
		}
	}
}

// Only call this when the probe's scalar result has been computed and none of
// its UsedValues pointers escape. Committed layout keeps its ordinary heap.
fn (mut state LayoutState) release_measurement() {
	mut arena := state.used_values_store.measurement_arena or { return }
	// The scratch slot owns the directory, pages and value chunks together.
	// Reset it once instead of visiting every hole to issue no-op frees.
	mut scratch := state.measurement_scratch_
	if scratch.slot != unsafe { nil } && !retain_scalar_measurement_pages {
		assert arena.chunk_pool_ == unsafe { nil }
		scratch.finish()
		return
	}
	for page in state.used_values_store.pages {
		free_measurement_allocation(page)
	}
	unsafe { state.used_values_store.pages.free() }
	state.used_values_store.pages = []&UsedValuesPage{}
	arena.release()
	// This releases `state` too. Finish through a value copy and never touch
	// the retired receiver afterwards.
	scratch.finish()
}

pub fn (mut state LayoutState) ensure_capacity(node_count u32) {
	state.used_values_store.ensure_capacity(node_count)
}

// The UsedValues for `node`, creating an empty one on first access (Layout::LayoutState::get_mutable).
pub fn (mut state LayoutState) get_mutable(node &NodeWithStyle) &UsedValues {
	mut values := state.ensure_used_values_for(node)
	values.ensure_mutable_line_boxes()
	return values
}

// Scalar box updates do not modify line buffers. Retained-layout replay and
// overflow computation use this private path to preserve immutable cache data.
fn (mut state LayoutState) mutable_box_values(node &NodeWithStyle) &UsedValues {
	return state.ensure_used_values_for(node)
}

// A validated retained snapshot already contains every resolved size. Preserve
// an existing record's address, or allocate raw storage, instead of resolving
// computed sizes which would immediately be overwritten by this complete copy.
fn (mut state LayoutState) restore_retained_values(node &NodeWithStyle,
	snapshot &UsedValues, containing ?&UsedValues) &UsedValues {
	return state.restore_layout_values(node, snapshot, containing, false)
}

fn (mut state LayoutState) restore_layout_values(node &NodeWithStyle,
	snapshot &UsedValues, containing ?&UsedValues, share_document_geometry bool) &UsedValues {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	mut values := state.restore_layout_record(node, snapshot, containing)
	if rare := snapshot.rare_ {
		if share_document_geometry && rare.can_share_for_measurement() && !rare.has_transient_svg_path() {
			// Both records belong to the document. Geometry setters detach
			// their record, and an immutable cached path is safe to share.
			mut source := unsafe { &UsedValues(snapshot) }
			source.rare_is_shared_ = true
			values.rare_is_shared_ = true
			return values
		}
		mut restored := rare.clone()
		restored.own_svg_path()
		values.rare_ = restored
		values.rare_is_shared_ = false
	}
	return values
}

// Restore the slot and its line-buffer alias. The caller finishes ownership of
// the rare geometry before publishing the record.
fn (mut state LayoutState) restore_layout_record(node &NodeWithStyle,
	snapshot &UsedValues, containing ?&UsedValues) &UsedValues {
	mut values := state.used_values_store.get(node.layout_index()) or {
		state.used_values_store.allocate(node.layout_index())
	}
	unsafe { *values = *snapshot }
	values.containing_block_used_values_ = containing
	values.borrow_retained_line_boxes(snapshot.line_boxes)
	return values
}

pub fn (mut state LayoutState) get(node &NodeWithStyle) &UsedValues {
	return state.ensure_used_values_for(node)
}

fn (mut state LayoutState) ensure_subgrid_storage() &LayoutStateSubgridStorage {
	if state.subgrid_storage_ == unsafe { nil } {
		state.subgrid_storage_ = &LayoutStateSubgridStorage{}
	}
	return state.subgrid_storage_
}

fn (state &LayoutState) cached_definite_height_dependency(index u32) ?bool {
	if state.height_dependency_storage_ == unsafe { nil } {
		return none
	}
	return state.height_dependency_storage_.values[index] or { return none }
}

fn (mut state LayoutState) cache_definite_height_dependency(index u32, depends bool) {
	// This memo contains only pass-local answers. Probes without a pass
	// arena still use their own measurement workspace.
	owner := if retain_document_height_dependencies {
		unsafe { &platform.Arena(nil) }
	} else {
		state.used_values_store.layout_pass_arena
	}
	mut allocations := enter_layout_pass_allocations(owner)
	defer { allocations.finish() }
	if state.height_dependency_storage_ == unsafe { nil } {
		state.height_dependency_storage_ = &LayoutStateHeightDependencyStorage{}
	}
	state.height_dependency_storage_.values[index] = depends
}

fn (mut state LayoutState) set_subgrid_axis_data(node &NodeWithStyle, columns bool, axis GridSubgridAxisData) {
	mut retained_scope := retain_geometry_allocations()
	defer { retained_scope.finish() }
	mut storage := state.ensure_subgrid_storage()
	mut data := storage.values[node.layout_index()] or { GridSubgridNodeData{} }
	mut line_names := [][]css.GridLineName{cap: axis.line_names.len}
	for line in axis.line_names {
		mut names := []css.GridLineName{cap: line.len}
		for name in line { names << css.GridLineName{name: name.name.clone(), implicit: name.implicit} }
		line_names << names
	}
	owned := GridSubgridAxisData{tracks: axis.tracks.clone(), line_names: line_names, gap: axis.gap,resolved:axis.resolved}
	if columns {
		data.columns = owned
	} else {
		data.rows = owned
	}
	storage.values[node.layout_index()] = data
}

fn (state &LayoutState) subgrid_axis_data(node &NodeWithStyle, columns bool) ?GridSubgridAxisData {
	if state.subgrid_storage_ == unsafe { nil } {
		return none
	}
	data := state.subgrid_storage_.values[node.layout_index()] or { return none }
	return if columns { data.columns } else { data.rows }
}

const clone_empty_measurement_lines = os.getenv('VOX_CLONE_EMPTY_MEASUREMENT_LINES') == '1'
const trace_empty_measurement_lines = os.getenv('VOX_TRACE_EMPTY_MEASUREMENT_LINES') == '1'

// LayoutState::populate_node_from(). Intrinsic sizing and partial subtree
// layout need the already-resolved geometry of an ancestor without making
// that ancestor part of the throwaway subtree. Keep the copied node and box
// metrics, but sever its containing-block pointer exactly like LibWeb does.
pub fn (mut state LayoutState) populate_node_from(mut source LayoutState, node &NodeWithStyle) &UsedValues {
	index := node.layout_index()
	if state.used_values_store.find(index) != unsafe { nil } {
		panic('VERIFY(!m_used_values_store.get(index))')
	}
	mut source_values := source.get(node)
	mut values := state.used_values_store.allocate_with_source(index, source_values)
	// allocate_populated initializes an independent empty array even when
	// reusing a slot. Preserve reserved capacity and detach retained lines.
	if source_values.line_boxes.cap != 0 || clone_empty_measurement_lines {
		values.line_boxes = if source_values.line_boxes_are_shared_ {
			copy_retained_inline_lines(source_values.line_boxes)
		} else {
			source_values.line_boxes.clone()
		}
	} else if trace_empty_measurement_lines {
		eprintln('Vox layout: skipped empty line clone')
	}
	values.containing_line_box_fragment = source_values.containing_line_box_fragment
	if source_values.inline_end_static_position_snapshot_ != unsafe { nil } {
		if source_values.inline_end_snapshot_arena_ == unsafe { nil } {
			values.inline_end_static_position_snapshot_ = source_values.inline_end_static_position_snapshot_
		} else {
			// An independently releasable source probe cannot lend arena storage.
			values.set_inline_end_static_position_rect(*source_values.inline_end_static_position_snapshot_)
		}
	}
	if source_rare := source_values.rare_ {
		if source_rare.can_share_for_measurement() {
			// Both owners detach before a rare-field mutation, preserving the
			// snapshot even when the committed source changes first.
			source_values.rare_is_shared_ = true
			values.rare_ = source_rare
			values.rare_is_shared_ = true
		} else {
			values.rare_ = source_rare.clone()
		}
	}
	if source.subgrid_storage_ != unsafe { nil } {
		if subgrid := source.subgrid_storage_.values[index] {
			mut storage := state.ensure_subgrid_storage()
			storage.values[index] = subgrid
		}
	}
	values.containing_block_used_values_ = none
	return values
}

fn (mut state LayoutState) ensure_used_values_for(node &NodeWithStyle) &UsedValues {
	index := node.layout_index()
	existing_values := state.used_values_store.find(index)
	if existing_values != unsafe { nil } {
		return existing_values
	}
	node_as_node := unsafe { &Node(node) }
	if subtree_root := state.subtree_root {
		root_as_node := unsafe { &Node(subtree_root) }
		if voidptr(subtree_root) != voidptr(node) && !root_as_node.is_inclusive_ancestor_of(node_as_node) {
			panic('LayoutState subtree root ${layout_debug_class_name(root_as_node)} <${layout_debug_tag(root_as_node)}> does not contain ${layout_debug_class_name(node_as_node)} <${layout_debug_tag(node_as_node)}>')
		}
	}
	mut containing_block_used_values := ?&UsedValues(none)
	if subtree_root := state.subtree_root {
		if voidptr(subtree_root) == voidptr(node) {
			if containing_block := node_as_node.containing_block() {
				if containing_block_node := unsafe { &Node(containing_block) }.as_node_with_style() {
					containing_block_used_values = state.try_get(containing_block_node)
				}
			}
		} else if !node_as_node.is_viewport() {
			containing_block := node_as_node.containing_block() or {
				panic('VERIFY(node.containing_block())')
			}
			containing_block_node := unsafe { &Node(containing_block) }.as_node_with_style() or {
				panic('containing block must have style')
			}
			containing_block_used_values = state.ensure_used_values_for(containing_block_node)
		}
	} else if !node_as_node.is_viewport() {
		if containing_block := node_as_node.containing_block() {
			containing_block_node := unsafe { &Node(containing_block) }.as_node_with_style() or {
				panic('containing block must have style')
			}
			containing_block_used_values = state.ensure_used_values_for(containing_block_node)
		}
	}
	mut used_values := state.used_values_store.allocate(index)
	used_values.set_node(node, containing_block_used_values)
	return used_values
}

// The UsedValues for `node`, or none if it has none yet (Layout::LayoutState::try_get_mutable).
pub fn (state &LayoutState) try_get(node &NodeWithStyle) ?&UsedValues {
	return state.used_values_store.get(node.layout_index())
}

pub fn (state &LayoutState) try_get_mutable(node &NodeWithStyle) ?&UsedValues {
	mut values := state.used_values_store.get(node.layout_index()) or { return none }
	values.ensure_mutable_line_boxes()
	return values
}

// --- CSSPixels helpers (the port's CSSPixels has no arithmetic operators) ---
// Raw fixed-point values fit exactly in i64 even with five operands. Clamp
// once after adding every contribution, so large edges can cancel margins
// without an intermediate saturation or a floating-point round trip.
fn css_pixels_sum2(a CSSPixels, b CSSPixels) CSSPixels {
	return a.plus(b)
}

fn css_pixels_sum3(a CSSPixels, b CSSPixels, c CSSPixels) CSSPixels {
	return css_pixels_from_wide_raw_sum(i64(a.raw_value()) + i64(b.raw_value()) + i64(c.raw_value()))
}

fn css_pixels_sum5(a CSSPixels, b CSSPixels, c CSSPixels, d CSSPixels, e CSSPixels) CSSPixels {
	return css_pixels_from_wide_raw_sum(i64(a.raw_value()) + i64(b.raw_value()) + i64(c.raw_value()) + i64(d.raw_value()) + i64(e.raw_value()))
}

fn css_pixels_from_wide_raw_sum(value i64) CSSPixels {
	if value > i64(CSSPixels.max().raw_value()) {
		return CSSPixels.max()
	}
	if value < i64(CSSPixels.min().raw_value()) {
		return CSSPixels.min()
	}
	return CSSPixels.from_raw(int(value))
}

fn css_pixel_point_add(a css.CSSPixelPoint, b css.CSSPixelPoint) css.CSSPixelPoint {
	return a.plus(b)
}

pub fn clamp_to_max_dimension_value(value CSSPixels) CSSPixels {
	if value.might_be_saturated() {
		return CSSPixels.nearest_value_for(f64(css.css_pixels_max_dimension_value))
	}
	return value
}
