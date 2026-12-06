module libjs

fn test_direct_frame_clearing_preserves_array_alias_and_reset_semantics() {
	defer { set_direct_frame_clears_for_testing(true) }
	for length in [0, 1, 2, 7, 16, 65] {
		mut cleared := [][]Value{}
		mut aliases := [][]Value{}
		for enabled in [false, true] {
			set_direct_frame_clears_for_testing(enabled)
			mut context := ExecutionContext{
				values:          []Value{len: length, init: Value.from_i32(i32(index + 10))}
				frame_id:        42
				program_counter: 7
				argument_count:  u32(length)
			}
			alias := context.values[..]
			context.clear_for_reuse(context.recyclable_call_environment())
			assert context.frame_id == 0 && context.program_counter == 0 && context.argument_count == 0
			assert context.reusable && context.function == none && context.realm == none
			for value in context.values {
				assert value.is_undefined()
			}
			cleared << context.values.clone()
			aliases << alias.clone()
		}
		assert cleared[0] == cleared[1]
		assert aliases[0] == aliases[1]
	}
}

fn test_bulk_frame_clearing_preserves_and_releases_held_constant_spans() {
	for start in [0, 3, 6] {
		mut context := ExecutionContext{
			values: []Value{len: 8, init: Value.from_i32(i32(index + 10))}
		}
		context.held = HeldConstants{
			start: u32(start)
			count: 2
			storage: context.values.data
		}
	context.clear_for_reuse(context.recyclable_call_environment())
		assert context.held.count == 2
		for index, value in context.values {
			if index == start || index == start + 1 {
				assert value.as_double() == index + 10
			} else {
				assert value.is_undefined()
			}
		}
		// The held values can extend past the next frame's logical length.
		backing := unsafe { &Value(context.values.data) }
		unsafe { context.values.len = start }
		context.release_held_constants()
		assert context.held.count == 0
		assert unsafe { backing[start].is_undefined() && backing[start + 1].is_undefined() }
	}
}

fn test_frame_value_span_leaves_adjacent_slots_untouched() {
	for count in 0 .. 18 {
		mut values := []Value{len: 24, init: Value.from_i32(i32(index + 1))}
		clear_frame_value_span(values.data, 3, count)
		for index, value in values {
			if index >= 3 && index < 3 + count {
				assert value.is_undefined()
			} else {
				assert value.as_double() == index + 1
			}
		}
	}
}
