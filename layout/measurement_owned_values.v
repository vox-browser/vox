module layout

import svg
import platform
import os

const copy_scalar_measurement_geometry = os.getenv('VOX_COPY_SCALAR_MEASUREMENT_GEOMETRY') == '1'
const scalar_measurement_geometry_diagnostics = os.getenv('VOX_SCALAR_MEASUREMENT_GEOMETRY_DIAGNOSTICS') == '1'

struct MeasurementCacheScope {
mut:
	arena &platform.Arena = unsafe { nil }
	entry platform.ArenaEntry
	retained platform.RetainedAllocationScope
}

fn (mut pool MeasurementUsedValuesChunkPool) enter_measurement_cache() MeasurementCacheScope {
	$if prealloc {
		if pool.scratch_enabled_ {
			if pool.measurement_cache_arena_ == unsafe { nil } {
				mut owner := platform.enter_retained_allocations()
				pool.measurement_cache_arena_ = platform.new_arena('layout measurements')
				owner.finish()
			}
			mut arena := pool.measurement_cache_arena_
			return MeasurementCacheScope{arena: arena, entry: arena.enter()}
		}
	}
	return MeasurementCacheScope{retained: platform.enter_retained_allocations()}
}

fn (mut cache MeasurementCacheScope) finish() {
	if cache.arena != unsafe { nil } {
		cache.arena.leave(cache.entry)
	} else {
		cache.retained.finish()
	}
}

// Shape-generated paths can belong to the producer's scratch arena. Own both
// array levels; a restored consumer also gets its own writable path arrays.
fn own_measurement_svg_path(path svg.Path) svg.Path {
	mut instructions := []svg.PathInstruction{cap: path.instructions.len}
	for instruction in path.instructions {
		instructions << svg.PathInstruction{ ...instruction, data: instruction.data.clone() }
	}
	return svg.Path{ instructions: instructions }
}

fn (rare &UsedValuesRareData) has_transient_svg_path() bool {
	geometry := rare.svg_geometry_ or { return false }
	return geometry.path != none && !geometry.path_is_document_owned
}

// The cold records already belong to this copy. Give their nested buffers
// independent storage before the source workspace retires.
fn (mut rare UsedValuesRareData) own_svg_path() {
	if mut geometry := rare.svg_geometry_ {
		if geometry.path_is_document_owned { return }
		if path := geometry.path {
			geometry.path = own_measurement_svg_path(path)
		}
	}
}

fn (mut rare UsedValuesRareData) own_grid_names() {
	if mut grid := rare.grid_geometry_ {
		grid.column_line_names = own_grid_line_names(grid.column_line_names)
		grid.row_line_names = own_grid_line_names(grid.row_line_names)
	}
}

// Copy probe data into the caller's measurement cache before the probe retires.
fn append_owned_measurement_values(mut snapshots []RetainedBlockValues,
	node &NodeWithStyle, values &UsedValues) {
	snapshots << RetainedBlockValues{
		node: node
		containing: retained_block_containing_node(values)
		values: *values
	}
	mut snapshot := unsafe { &snapshots[snapshots.len - 1].values }
	own_measurement_snapshot(mut snapshot, values)
}

fn own_measurement_snapshot(mut snapshot UsedValues, values &UsedValues) {
	snapshot.containing_block_used_values_ = none
	snapshot.line_boxes = clone_inline_layout_lines(values.line_boxes, false)
	snapshot.line_boxes_are_shared_ = false
	snapshot.inline_end_static_position_snapshot_ = unsafe { nil }
	snapshot.inline_end_snapshot_arena_ = unsafe { nil }
	if position := values.inline_end_static_position_rect() {
		snapshot.set_inline_end_static_position_rect(position)
	}
	if source := snapshot.rare_ {
		mut rare := source.clone()
		rare.own_svg_path()
		rare.own_grid_names()
		snapshot.rare_ = rare
		snapshot.rare_is_shared_ = false
	}
}

fn (mut values UsedValues) publish_measurement_lines(state &LayoutState,
	node &NodeWithStyle, measured []LineBox) {
	previous := previous_pass_line_boxes(state, node) or { []LineBox{} }
	lines := if published_line_boxes_equal(previous, measured) {
		previous
	} else {
		own_inline_layout_lines(measured)
	}
	values.borrow_retained_line_boxes(lines)
}

// The source measurement cache retires with the pass. An equal scalar record
// from the previous pass can survive through the document's storage instead.
fn (state &LayoutState) previous_measurement_scalars(node &NodeWithStyle,
	snapshot &UsedValues) ?&UsedValuesRareData {
	if copy_scalar_measurement_geometry { return none }
	measured := snapshot.rare_ or { return none }
	if measured.grid_geometry_ != none || measured.svg_geometry_ != none { return none }
	mut previous := unsafe { previous_pass_used_values(state, node) or { return none } }
	rare := previous.rare_ or { return none }
	if rare.grid_geometry_ != none || rare.svg_geometry_ != none || *rare != *measured {
		return none
	}
	owner := node.document().native_storage()
	if owner == unsafe { nil } || !owner.arena.contains(voidptr(rare)) { return none }
	previous.rare_is_shared_ = true
	if scalar_measurement_geometry_diagnostics {
		eprintln('VOX_SCALAR_MEASUREMENT_GEOMETRY shared_bytes=${sizeof(UsedValuesRareData)}')
	}
	return rare
}

// Other probes may borrow immutable cache payloads. A committed consumer
// outlives the pool and owns every part of the replayed geometry.
fn (mut state LayoutState) restore_measurement_values(node &NodeWithStyle, snapshot &UsedValues,
	containing ?&UsedValues, publish bool) {
	if !publish {
		_ = state.restore_retained_values(node, snapshot, containing)
		return
	}
	mut retained := platform.enter_retained_allocations()
	mut values := if rare := state.previous_measurement_scalars(node, snapshot) {
		mut restored := state.restore_layout_record(node, snapshot, containing)
		restored.rare_ = rare
		restored.rare_is_shared_ = true
		restored
	} else {
		state.restore_retained_values(node, snapshot, containing)
	}
	if position := values.inline_end_static_position_rect() {
		values.set_inline_end_static_position_rect(position)
	}
	if mut rare := values.rare_ {
		rare.own_grid_names()
	}
	retained.finish()
	values.publish_measurement_lines(state, node, snapshot.line_boxes)
}
