module layout

import dom
import html

fn flexible_contribution_grid_data(document &dom.Document, id string) dom.LayoutGridData {
	element := document.get_element_by_id(id) or { panic('missing ${id}') }
	node := element.as_node().layout_node() or { panic('missing ${id} layout') }
	return node.used_grid_data()
}

fn test_flexible_grid_phases_measure_nested_breakable_content_and_live_changes() {
	for chromium in [false, true] {
		mut document := html.parse_document('<!doctype html><style>
			html,body{margin:0}.outer{display:grid;width:50px}
			.item{display:grid;min-width:0;grid-template-columns:1fr}
			span{display:inline-block;width:60px;height:10px}
			#minimum{grid-template-columns:minmax(min-content,1fr)}
			#maximum{grid-template-columns:minmax(max-content,1fr)}
			#spanning{grid-template-columns:minmax(max-content,1fr) minmax(max-content,2fr)}
			#spanning>.item{grid-column:span 2}
		</style>
		<div class="outer" id="minimum"><div class="item"><div><span></span><wbr><span></span></div></div></div>
		<div class="outer" id="maximum"><div class="item"><div><span></span><wbr><span></span></div></div></div>
		<div class="outer" id="spanning"><div class="item"><div><span></span><wbr><span></span></div></div></div>')
		defer { document.finalize() }
		if chromium { document.set_font_rendering_policy(.chromium) }
		_ = layout_document_typed_in_viewport(document, 800, 600)
		assert flexible_contribution_grid_data(document, 'minimum').columns == [60.0]
		assert flexible_contribution_grid_data(document, 'maximum').columns == [120.0]
		assert flexible_contribution_grid_data(document, 'spanning').columns == [40.0, 80.0]
		mut minimum := document.get_element_by_id('minimum') or { panic('missing minimum') }
		minimum.set_attribute_value('style', 'width:150px')
		_ = layout_document_typed_in_viewport(document, 800, 600)
		assert flexible_contribution_grid_data(document, 'minimum').columns == [150.0]
		minimum.set_attribute_value('style', 'width:50px;grid-template-columns:minmax(max-content,1fr)')
		_ = layout_document_typed_in_viewport(document, 800, 600)
		assert flexible_contribution_grid_data(document, 'minimum').columns == [120.0]
	}
}

fn test_flexible_grid_row_contributions_keep_intrinsic_limits_and_scroll_minimums() {
	for chromium in [false, true] {
		mut document := html.parse_document('<!doctype html><style>
			html,body{margin:0}.grid{display:grid;width:100px;align-content:start}
			.item{display:grid;min-height:0}.content{height:100px}
			#limited{height:min-content;max-height:50px;grid-template-rows:minmax(0px,1fr)}
			#maximum{height:max-content;grid-template-rows:minmax(max-content,1fr)}
			#scroll{height:max-content;grid-template-rows:minmax(auto,0fr)}
			#scroll>.item{overflow:auto}
		</style>
		<div class="grid" id="limited"><div class="item"><div class="content"></div></div></div>
		<div class="grid" id="maximum"><div class="item"><div class="content"></div></div></div>
		<div class="grid" id="scroll"><div class="item"><div class="content"></div></div></div>')
		defer { document.finalize() }
		if chromium { document.set_font_rendering_policy(.chromium) }
		_ = layout_document_typed_in_viewport(document, 800, 600)
		assert flexible_contribution_grid_data(document, 'limited').rows == [100.0]
		assert flexible_contribution_grid_data(document, 'maximum').rows == [100.0]
		assert flexible_contribution_grid_data(document, 'scroll').rows == [0.0]
	}
}

fn test_flexible_grid_phase_mask_keeps_zero_fraction_and_min_content_rows() {
	fixed := GridTrack{minimum_intrinsic: true, max_content_min: true}
	zero_fraction := GridTrack{flexible: true, minimum_intrinsic: true, auto_min: true}
	indefinite := AvailableSize.make_indefinite()
	assert grid_flexible_minimum_phase_mask([fixed], true, indefinite) == 0
	assert grid_flexible_minimum_phase_mask([fixed, zero_fraction], true, indefinite) == 0b0001
	assert grid_flexible_minimum_phase_mask([zero_fraction], true, AvailableSize.make_max_content()) == 0b0101
	fixed_min_fraction := GridTrack{flexible: true, flex: 1}
	assert grid_flexible_minimum_phase_mask([fixed_min_fraction], true, AvailableSize.make_min_content()) == 0
	assert grid_flexible_minimum_phase_mask([fixed_min_fraction], false, AvailableSize.make_min_content()) == 0b0001
	maximum_min_fraction := GridTrack{...zero_fraction, max_content_min: true}
	assert grid_flexible_minimum_phase_mask([maximum_min_fraction], true, AvailableSize.make_max_content()) == 0b1111
}

fn test_inactive_flexible_grid_phases_preserve_base_and_growth_limit_floors() {
	mut state := LayoutState.new()
	container := &Node{}
	container_state := &UsedValues{}
	mut tracks := [
		GridTrack{base_size: CSSPixels.new(-3), growth_limit: CSSPixels.new(-4), has_growth_limit: true},
		GridTrack{base_size: CSSPixels.new(12), growth_limit: CSSPixels.new(5), has_growth_limit: true},
		GridTrack{base_size: CSSPixels.new(15)},
	]
	increase_grid_flexible_tracks_for_spanning_items(mut state, container, container_state, mut tracks,
		[GridItemPlacement{column_span: 3}], true, AvailableSize.make_indefinite(),
		CSSPixels.new(2), CSSPixels.new(0), false)
	assert tracks[0].base_size == CSSPixels.new(0) && tracks[0].growth_limit == CSSPixels.new(0)
	assert tracks[1].base_size == CSSPixels.new(12) && tracks[1].growth_limit == CSSPixels.new(12)
	assert tracks[2].base_size == CSSPixels.new(15) && !tracks[2].has_growth_limit
}
