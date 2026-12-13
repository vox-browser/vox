@[has_globals]
module layout

import css
import os

const disable_committed_grid_measurement_reuse = os.getenv('VOX_DISABLE_COMMITTED_GRID_MEASUREMENT_REUSE') != ''
const committed_grid_measurement_diagnostics = os.getenv('VOX_COMMITTED_GRID_MEASUREMENT_DIAGNOSTICS') != ''
const disable_unused_measurement_heights = os.getenv('VOX_DISABLE_UNUSED_MEASUREMENT_HEIGHTS') != ''
const retain_explicit_grid_row_height_rejections = os.getenv('VOX_RETAIN_EXPLICIT_GRID_ROW_HEIGHT_REJECTIONS') != ''
const retain_absolute_measurement_height_rejections = os.getenv('VOX_RETAIN_ABSOLUTE_MEASUREMENT_HEIGHT_REJECTIONS') != ''
const unused_measurement_height_diagnostics = os.getenv('VOX_UNUSED_MEASUREMENT_HEIGHT_DIAGNOSTICS') != ''

__global committed_grid_measurement_reported bool
__global unused_measurement_height_reported bool

// A closed subtree with only implicit auto rows and no height-dependent
// descendants cannot read a more distant ancestor's block-size basis. The
// root's dimensions, available space and immediate containing block remain
// exact in the key. Inspect the full captured tree, including below fixed
// heights, so mutation validation also protects this conservative proof.
// Explicit row tracks size against the grid's own block size, which is either
// keyed (the root) or produced inside the captured subtree. Only percentage
// tracks resolve against that basis directly; measurement keys admit the
// others, while the automatic-height seed keeps implicit auto rows only.
fn grid_rows_resolve_without_percentages(node &Node) bool {
	computed := node.computed_values()
	return grid_tracks_resolve_without_percentages(computed.grid_template_rows().track_list())
		&& grid_tracks_resolve_without_percentages(computed.grid_auto_rows().track_list())
}

fn grid_tracks_resolve_without_percentages(tracks []css.ExplicitGridTrack) bool {
	for track in tracks {
		value := track.value_
		match value {
			css.GridSize {
				if !grid_size_resolves_without_percentage(value) { return false }
			}
			css.GridMinMax {
				if !grid_size_resolves_without_percentage(value.min_grid_size())
					|| !grid_size_resolves_without_percentage(value.max_grid_size()) { return false }
			}
			css.GridRepeat {
				if !grid_tracks_resolve_without_percentages(value.grid_track_size_list.track_list()) { return false }
			}
		}
	}
	return true
}

fn grid_size_resolves_without_percentage(size css.GridSize) bool {
	value := size.value_
	return match value {
		css.Size { !value.contains_percentage() }
		css.CalculatedStyleValue { !value.contains_percentage() }
		css.Flex { true }
	}
}

fn grid_measurement_external_heights_are_unused(inputs []RetainedInlineInput, explicit_rows bool) bool {
	for index, input in inputs {
		node := input.node
		computed := input.style
		// An absolute descendant whose containing and static-position blocks
		// are inside the captured subtree reads only heights covered here.
		if (node.is_absolutely_positioned() && (index == 0 || retain_absolute_measurement_height_rejections
			|| !measurement_absolute_dependencies_are_internal(inputs[0].node, node)))
			|| computed.writing_mode() != .horizontal_tb
			|| (node.display().is_grid_inside() && !flex_grid_has_only_implicit_auto_rows(node)
			&& (!explicit_rows || retain_explicit_grid_row_height_rejections
			|| !grid_rows_resolve_without_percentages(node))) {
			return false
		}
		for property in [css.PropertyID.height, .min_height, .max_height, .top, .bottom] {
			if computed.size_value(property).contains_percentage() { return false }
		}
		if computed.flex_basis().size.contains_percentage()
			|| computed.gap_value(.row_gap).length_percentage.contains_percentage() {
			return false
		}
		if node.is_flex_item() && property_is_auto(computed, .height) {
			if box := node.as_box() {
				if box.has_preferred_aspect_ratio() { return false }
			}
		}
	}
	return true
}

fn committed_grid_measurement_keys_match(a &GridMeasurementKey, b &GridMeasurementKey) bool {
	return grid_measurement_keys_match_with_height_policy(a, b, false)
}

// Only a caller with a current, height-independent closed-subtree proof may
// ignore these numeric values. Definite root sizes and immediate containing
// block definiteness still participate, as do all widths, constraints and edges.
fn grid_measurement_keys_match_with_height_policy(a &GridMeasurementKey, b &GridMeasurementKey,
	unused_heights bool) bool {
	if a.space != b.space || a.width != b.width
		|| ((!unused_heights || a.definite_height) && a.height != b.height)
		|| a.definite_width != b.definite_width || a.definite_height != b.definite_height
		|| a.width_constraint != b.width_constraint || a.height_constraint != b.height_constraint
		|| a.edges != b.edges || a.containing_node != b.containing_node
		|| a.containing_width != b.containing_width
		|| (!unused_heights && a.containing_height != b.containing_height)
		|| a.containing_definite_width != b.containing_definite_width
		|| a.containing_definite_height != b.containing_definite_height
		|| a.external_bases.len != b.external_bases.len {
		return false
	}
	for index in 0 .. a.external_bases.len {
		x := a.external_bases[index]
		y := b.external_bases[index]
		if x.node != y.node || x.present != y.present || x.width != y.width
			|| x.definite_width != y.definite_width { return false }
	}
	return true
}

fn report_unused_measurement_heights() {
	if unused_measurement_height_diagnostics && !unused_measurement_height_reported {
		unused_measurement_height_reported = true
		eprintln('Vox measurement heights: reused closed geometry across unused stored heights')
	}
}

fn report_committed_grid_measurement_reuse() {
	if committed_grid_measurement_diagnostics && !committed_grid_measurement_reported {
		committed_grid_measurement_reported = true
		eprintln('Vox grid measurement: promoted measured grid into committed geometry')
	}
}
