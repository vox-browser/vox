module layout

import css
import dom
import svg

fn test_published_measurement_outlives_its_layout_pass() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut owner := document.enter_native_storage()
	defer {
		owner.finish()
		document.finalize()
		document.release_native_storage()
	}
	node := NodeWithStyle.new(document, none, css.ComputedProperties.new())
	mut state := LayoutState.new()
	state.enable_measurement_chunk_pool()
	mut pool := state.measurement_chunk_pool_
	pool.scratch_enabled_ = true
	mut probe := state.new_measurement_for_subtree(node)
	mut measured := probe.get_mutable(node)
	measured.line_boxes << LineBox.new(.ltr, .horizontal_tb)
	measured.line_boxes[0].inline_length_ = CSSPixels.new(80)
	measured.set_grid_line_names([['start'], ['end']], [[]string{}])
	measured.set_inline_end_static_position_rect(StaticPositionRect{rect: css.CSSPixelRect.new(7, 8, 9, 10)})
	measured.set_computed_svg_path(svg.Path{
		instructions: [svg.PathInstruction{type_: .move, data: [f64(7), 8]}]
	})
	mut entry := pool.enter_measurement_cache()
	mut snapshots := []RetainedBlockValues{cap: 1}
	append_owned_measurement_values(mut snapshots, node, measured)
	entry.finish()
	probe.release_measurement()
	if pool.measurement_cache_arena_ != unsafe { nil } {
		assert pool.measurement_cache_arena_.contains(snapshots[0].values.line_boxes.data)
	}
	snapshot := unsafe { &snapshots[0] }
	state.restore_measurement_values(snapshot.node, &snapshot.values, none,
		pool.measurement_cache_arena_ != unsafe { nil })
	state.release_measurement_chunk_pool()
	result := state.try_get(node) or { panic('missing published geometry') }
	assert result.line_boxes[0].inline_length_.raw_value() == CSSPixels.new(80).raw_value()
	assert result.grid_column_line_names()[0][0] == 'start'
	position := result.inline_end_static_position_rect() or { panic('missing inline end') }
	assert position.rect.left_value() == 7
	path := result.computed_svg_path() or { panic('missing SVG geometry') }
	assert path.instructions[0].data[0] == 7
}

fn test_published_measurement_reuses_exact_previous_lines() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut owner := document.enter_native_storage()
	defer {
		owner.finish()
		document.finalize()
		document.release_native_storage()
	}
	node := NodeWithStyle.new(document, none, css.ComputedProperties.new())
	mut previous := LayoutState.new()
	mut published := previous.get_mutable(node)
	published.line_boxes << LineBox.new(.ltr, .horizontal_tb)
	published.line_boxes[0].inline_length_ = CSSPixels.new(80)
	for width in [80, 81] {
		mut state := LayoutState.new()
		state.previous_state_ = previous
		state.enable_measurement_chunk_pool()
		mut pool := state.measurement_chunk_pool_
		pool.scratch_enabled_ = true
		mut probe := state.new_measurement_for_subtree(node)
		mut measured := probe.get_mutable(node)
		measured.line_boxes << LineBox.new(.ltr, .horizontal_tb)
		measured.line_boxes[0].inline_length_ = CSSPixels.new(width)
		mut entry := pool.enter_measurement_cache()
		mut snapshots := []RetainedBlockValues{cap: 1}
		append_owned_measurement_values(mut snapshots, node, measured)
		entry.finish()
		probe.release_measurement()
		entry_values := unsafe { &snapshots[0].values }
		state.restore_measurement_values(node, entry_values, none, true)
		state.release_measurement_chunk_pool()
		result := state.try_get(node) or { panic('missing published geometry') }
		assert result.line_boxes[0].inline_length_.raw_value() == CSSPixels.new(width).raw_value()
		assert (result.line_boxes.data == published.line_boxes.data) == (width == 80)
		mut writable := state.get_mutable(node)
		writable.line_boxes[0].inline_length_ = CSSPixels.new(99)
		assert published.line_boxes[0].inline_length_.raw_value() == CSSPixels.new(80).raw_value()
	}
}

fn test_published_measurement_reuses_only_equal_document_owned_scalars() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut owner := document.enter_native_storage()
	defer {
		owner.finish()
		document.finalize()
		document.release_native_storage()
	}
	node := NodeWithStyle.new(document, none, css.ComputedProperties.new())
	for baseline in [12, 13] {
		mut previous := LayoutState.new()
		mut old := previous.get_mutable(node)
		old.set_derived_baselines(CSSPixels.new(12), CSSPixels.new(16))
		old_rare := old.rare_ or { panic('missing previous geometry') }
		mut current := LayoutState.new()
		current.previous_state_ = previous
		current.enable_measurement_chunk_pool()
		mut pool := current.measurement_chunk_pool_
		pool.scratch_enabled_ = true
		mut probe := current.new_measurement_for_subtree(node)
		mut measured := probe.get_mutable(node)
		measured.set_derived_baselines(CSSPixels.new(baseline), CSSPixels.new(16))
		mut entry := pool.enter_measurement_cache()
		mut snapshots := []RetainedBlockValues{cap: 1}
		append_owned_measurement_values(mut snapshots, node, measured)
		entry.finish()
		probe.release_measurement()
		snapshot := unsafe { &snapshots[0].values }
		current.restore_measurement_values(node, snapshot, none, true)
		current.release_measurement_chunk_pool()
		mut restored := current.get_mutable(node)
		actual_rare := restored.rare_ or { panic('missing restored geometry') }
		should_share := baseline == 12 && !copy_scalar_measurement_geometry
			&& document.native_storage() != unsafe { nil }
		assert (voidptr(actual_rare) == voidptr(old_rare)) == should_share
		old.set_derived_baselines(CSSPixels.new(25), CSSPixels.new(30))
		assert restored.derived_first_baseline()? == CSSPixels.new(baseline)
		restored.set_derived_baselines(CSSPixels.new(37), CSSPixels.new(41))
		assert old.derived_first_baseline()? == CSSPixels.new(25)
		assert restored.derived_first_baseline()? == CSSPixels.new(37)
	}
}
