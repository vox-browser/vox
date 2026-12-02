module layout

import html
import platform

fn test_paint_plan_retires_builder_storage_and_keeps_box_identity() {
	mut box := BlockBox{ tag_name: 'root', stacking_context: true }
	for i in 0 .. 256 {
		box.children << BlockBox{
			tag_name:         'child'
			stacking_context: true
			z_index:          i % 7 - 3
			opacity:          if i % 11 == 0 { 0.0 } else { 1.0 }
		}
	}
	mut arena := platform.new_arena('retained paint plans')
	entry := arena.enter()
	entries, steps := box.compatibility_paint_plan()
	hit_steps := box.compatibility_hit_test_steps(entries.len, [])
	arena.leave(entry)
	assert entries.len == 257
	assert steps.len < hit_steps.len
	assert entries.cap == entries.len
	assert steps.cap == steps.len
	assert hit_steps.cap == hit_steps.len
	for step in steps {
		assert step.entry_index >= 0 && step.entry_index < entries.len
		assert voidptr(entries[step.entry_index].box) == voidptr(step.box)
	}
	for i in 0 .. box.children.len {
		mut found := false
		for step in hit_steps {
			if voidptr(step.box) == voidptr(unsafe { &box.children[i] }) { found = true }
		}
		assert found
	}
	$if prealloc {
		retained_bytes := entries.len * int(sizeof(PaintOrderEntry)) +
			(steps.len + hit_steps.len) * int(sizeof(CompatibilityPaintStep))
		assert arena.usage().used <= retained_bytes + 256
	}
	arena.release()
}

fn test_stacking_plan_reuses_storage_after_rebuild_and_relayout() {
	mut document := html.parse_document('<!doctype html><style>html,body{margin:0}#target{position:absolute;right:10px;top:0;width:30px;height:20px;background:red}</style><div id="target"></div>')
	defer { document.finalize() }
	enable_native_paint_tree_storage(document)
	_ = layout_document_typed_in_viewport(document, 320, 200)
	target := document.get_element_by_id('target')?
	first := document_layout_result(document)?
	list := document.record_display_list()?
	scene := retain_display_list_scene(list)
	defer { release_display_list_scene(scene) }
	commands := list.dump()
	assert voidptr(document.element_from_point(290, 10)?) == voidptr(target)
	assert first.paint_order.len > 0 && first.paint_steps.len > 0
	order := first.paint_order.data
	steps := first.paint_steps.data
	previous_context := voidptr(first.stacking_context)

	document.invalidate_stacking_context_tree()
	assert voidptr(document.element_from_point(290, 10)?) == voidptr(target)
	assert voidptr(first.stacking_context) != previous_context
	assert (first.paint_order.data == order) == !rebuild_stacking_plan_buffers
	assert (first.paint_steps.data == steps) == !rebuild_stacking_plan_buffers

	second_order := first.paint_order.data
	second_steps := first.paint_steps.data
	_ = layout_document_typed_in_viewport(document, 370, 200)
	assert voidptr(document.element_from_point(340, 10)?) == voidptr(target)
	assert voidptr(document.element_from_point(290, 10)?) != voidptr(target)
	second := document_layout_result(document)?
	assert voidptr(second) != voidptr(first)
	assert (second.paint_order.data == second_order) == !rebuild_stacking_plan_buffers
	assert (second.paint_steps.data == second_steps) == !rebuild_stacking_plan_buffers
	if !rebuild_stacking_plan_buffers {
		assert first.paint_order.cap == 0 && first.paint_steps.cap == 0
	}
	assert list.dump() == commands
}
