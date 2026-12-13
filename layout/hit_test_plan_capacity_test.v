module layout

import html

fn test_preallocated_hit_plan_preserves_every_phase_and_transparent_context() {
	mut document := html.parse_document('<!doctype html><style>html,body{margin:0}.float{float:left}.inline{display:inline-block}.positioned{position:relative}.transparent{opacity:0}.singular{transform:scale(0)}.negative{position:relative;z-index:-2}.positive{position:relative;z-index:2}</style><div><div class="float">float</div><span class="inline">inline</span><div class="positioned"><div class="transparent">transparent</div></div><div class="singular">singular</div><div class="negative">negative</div><div class="positive">positive</div></div>')
	defer { document.finalize() }
	result := run_document_layout(document, 400, 200) or { panic('missing layout') }
	box := renderer_box_from_document_layout_result(result, 400, 200)
	entries := box.paint_order_entries()
	mut previous := []CompatibilityPaintStep{}
	box.collect_compatibility_stacking_context_paint_steps(mut previous, true)
	actual := box.compatibility_hit_test_steps(entries.len, [])
	assert actual.len == previous.len
	assert actual.cap == actual.len
	for index, step in actual {
		assert step.box == previous[index].box
		assert step.phase == previous[index].phase
	}
}

fn test_document_sized_hit_plan_retains_only_emitted_phase_slots() {
	mut document := html.parse_document('<!doctype html><main>' + '<div><span>comment</span><br>reply</div>'.repeat(300) + '</main>')
	defer { document.finalize() }
	result := run_document_layout(document, 400, 200) or { panic('missing layout') }
	box := renderer_box_from_document_layout_result(result, 400, 200)
	entries := box.paint_order_entries()
	actual := box.compatibility_hit_test_steps(entries.len, [])
	assert actual.len > 1000
	assert actual.len <= entries.len * compatibility_paint_phase_count
	assert actual.cap == actual.len
	assert actual.len > actual.cap / 2
}

fn test_hit_plan_reuses_storage_across_relayout_and_rebuilds_box_references() {
	mut document := html.parse_document('<!doctype html><style>html,body{margin:0}#target{position:absolute;right:10px;top:0;width:30px;height:20px}</style><div id="target"></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 320, 200)
	target := document.get_element_by_id('target') or { panic('missing target') }
	assert voidptr(document.element_from_point(290, 10)?) == voidptr(target)
	first := document_layout_result(document) or { panic('missing first layout') }
	first_data := first.hit_test_steps.data
	assert first.hit_test_steps.len > 0

	_ = layout_document_typed_in_viewport(document, 370, 200)
	assert voidptr(document.element_from_point(340, 10)?) == voidptr(target)
	assert voidptr(document.element_from_point(290, 10)?) != voidptr(target)
	second := document_layout_result(document) or { panic('missing second layout') }
	assert voidptr(second) != voidptr(first)
	assert first.hit_test_steps.cap == 0
	assert second.hit_test_steps.len > 0
	assert (second.hit_test_steps.data == first_data) == !rebuild_hit_test_plan_buffers

	second_data := second.hit_test_steps.data
	document.invalidate_stacking_context_tree()
	assert second.hit_test_steps.len == 0
	assert voidptr(document.element_from_point(340, 10)?) == voidptr(target)
	assert (second.hit_test_steps.data == second_data) == !rebuild_hit_test_plan_buffers
}
