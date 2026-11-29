module libjs

import platform

fn test_retired_frame_buffer_can_back_a_different_layout() {
	mut stack := InterpreterStack.new()
	for _ in 0 .. reusable_context_count_limit {
		assert stack.allocate_reusable(6, [], 0) != none
	}
	mut old := stack.allocate_reusable(5, [Value.from_i32(7)], 32) or { panic('old frame') }
	old.set_argument(0, Value.from_i32(41))
	old.set_argument(31, Value.from_i32(42))
	old_data := old.values.data
	old_id := old.frame_id
	stack.deallocate(0)

	reuses_buffer := use_retired_frame_buffers() && !drop_evicted_frame_records
	assert stack.retired_values.buffers.len == if reuses_buffer { 1 } else { 0 }
	mut replacement := stack.allocate_reusable(6, [Value.from_i32(21)], 30) or { panic('new frame') }
	assert (replacement.values.data == old_data) == reuses_buffer
	assert replacement.frame_id > old_id && stack.top() == frame_size_in_bytes(37)
	assert replacement.values.len == 37
	assert replacement.values[4].is_special_empty_value() && replacement.values[5].is_undefined()
	assert replacement.values[6].as_i32() == 21
	assert replacement.argument(0).is_undefined() && replacement.argument(29).is_undefined()
	assert stack.retired_values.bytes == 0
	stack.deallocate(0)
}

fn test_frame_value_pool_keeps_a_bounded_set_of_clean_buffers() {
	if !use_retired_frame_buffers() { return }
	mut pool := FrameValuePool{}
	// Admit only one of these buffers within the byte budget.
	count := int(retired_frame_buffer_budget / uint(sizeof(Value)) / 2) + 1
	assert pool.retain([]Value{len: count})
	replacement := []Value{len: count, init: Value.from_i32(42)}
	ptr := replacement.data
	assert pool.retain(replacement)
	assert pool.buffers.len == 1 && pool.bytes == uint(count) * uint(sizeof(Value))
	assert pool.take(u64(count / 2)).len == 0
	buffer := pool.take(u64(count))
	assert buffer.data == ptr && buffer[0].is_undefined() && buffer.last().is_undefined()
	assert pool.buffers.len == 0 && pool.bytes == 0

	for _ in 0 .. retired_frame_buffer_limit + 1 {
		assert pool.retain([]Value{len: 1})
	}
	assert pool.buffers.len == retired_frame_buffer_limit
	assert pool.bytes == uint(retired_frame_buffer_limit) * uint(sizeof(Value))
}

fn test_frame_value_pool_keeps_small_evicted_buffers_by_capacity() {
	if !use_retired_frame_buffers() || drop_spare_frame_buffers { return }
	mut pool := FrameValuePool{}
	first := []Value{len: 3, init: Value.from_i32(9)}
	first_data := first.data
	assert pool.retain(first)
	for _ in 0 .. retired_frame_buffer_limit {
		assert pool.retain([]Value{len: 2})
	}
	// The oldest buffer left the bounded list but stays available.
	assert pool.buffers.len == retired_frame_buffer_limit
	assert pool.spare_bytes == 3 * u64(sizeof(Value))
	buffer := pool.take(3)
	assert buffer.data == first_data && buffer.len == 3 && buffer.cap == 3
	assert buffer[0].is_undefined() && buffer[1].is_undefined() && buffer[2].is_undefined()
	assert pool.spare_bytes == 0 && pool.take(3).len == 0
}

// A buffer from the collected heap is left to the collector instead.
fn test_frame_value_pool_drops_evicted_buffers_the_collected_heap_owns() {
	if !use_retired_frame_buffers() || drop_spare_frame_buffers { return }
	entered := platform.js_heap_enter()
	collected := []Value{len: 3}
	platform.js_heap_leave(entered)
	if !platform.js_heap_owns(collected.data) { return }
	mut pool := FrameValuePool{}
	assert pool.retain(collected)
	for _ in 0 .. retired_frame_buffer_limit {
		assert pool.retain([]Value{len: 2})
	}
	assert pool.buffers.len == retired_frame_buffer_limit
	assert pool.spare_bytes == 0 && pool.take(3).len == 0
}
