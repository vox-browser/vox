module css

import dom
import platform

fn test_presentational_hint_order_keeps_last_value_and_source_order() {
	ids := [PropertyID.width, .height, .width, .color, .width, .color, .height, .fill,
		.stroke, .fill, .opacity, .stroke, .width]
	for count in 0 .. ids.len + 1 {
		mut hints := []StyleProperty{}
		mut expected := []int{}
		for i in 0 .. count {
			hints << StyleProperty{
				property_id: ids[i]
				value: &dom.StyleValue{css_text: i.str()}
			}
			if ids[i] !in ids[i + 1..count] { expected << i }
		}
		deduplicate_presentational_hints(mut hints)
		assert hints.len == expected.len
		for i, index in expected {
			assert hints[i].property_id == ids[index]
			assert hints[i].value.css_text == index.str()
		}
	}
}

fn test_small_hint_lists_need_no_temporary_arena_storage() {
	$if !prealloc { return }
	if trace_hint_lists { return }
	mut arena := platform.new_arena('presentation hint checks')
	defer { arena.release() }
	entry := arena.enter()
	defer { arena.leave(entry) }
	mut hints := []StyleProperty{cap: 8}
	value := &dom.StyleValue{css_text: '1px'}
	for id in [PropertyID.x, .y, .width, .height, .rx, .ry, .fill, .stroke] {
		hints << StyleProperty{property_id: id, value: value}
	}
	before := arena.usage().used
	for _ in 0 .. 256 { deduplicate_presentational_hints(mut hints) }
	used := arena.usage().used - before
	eprintln('Presentation hint temporary bytes: ${used}')
	if !retain_hint_map { assert used == 0 }
	assert hints.len == 8
}
