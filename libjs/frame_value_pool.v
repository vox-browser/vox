module libjs

import os

const retired_frame_buffer_limit = 64
const retired_frame_buffer_budget = uint(512 * 1024)
const drop_retired_frame_buffers = os.getenv('VOX_LIBJS_DROP_RETIRED_FRAME_BUFFERS') != ''

struct FrameValueBuffer {
	values []Value
}

// Preallocated buffers can stay mapped after a frame drops them. Keep a
// bounded set of dead buffers for later frame allocation misses.
struct FrameValuePool {
mut:
	buffers      []FrameValueBuffer
	bytes        uint
	reuses       u64
	reused_bytes u64
}

fn use_retired_frame_buffers() bool {
	$if prealloc {
		return !drop_retired_frame_buffers
	} $else {
		return false
	}
}

fn (mut pool FrameValuePool) retain(values []Value) bool {
	bytes := uint(values.cap) * uint(sizeof(Value))
	if !use_retired_frame_buffers() || bytes == 0 || bytes > retired_frame_buffer_budget {
		return false
	}
	for pool.buffers.len >= retired_frame_buffer_limit || pool.bytes + bytes > retired_frame_buffer_budget {
		oldest := pool.buffers[0].values
		oldest_bytes := uint(oldest.cap) * uint(sizeof(Value))
		pool.buffers.delete(0)
		pool.bytes -= oldest_bytes
		$if prealloc {
			unsafe { prealloc_discard_pages(oldest.data, oldest_bytes) }
		}
	}
	// Retired buffers never have a surviving view. Clear all slots,
	// including held constants and capacity outside the last layout.
	unsafe { vmemset(values.data, 0, int(bytes)) }
	push_within_capacity(mut pool.buffers, FrameValueBuffer{ values: values })
	pool.bytes += bytes
	return true
}

fn (mut pool FrameValuePool) take(count u64) []Value {
	mut best := -1
	mut best_capacity := count + count / 4 + 1
	for index := pool.buffers.len - 1; index >= 0; index-- {
		capacity := u64(pool.buffers[index].values.cap)
		if capacity >= count && capacity < best_capacity {
			best = index
			best_capacity = capacity
			if capacity == count { break }
		}
	}
	if best < 0 { return []Value{} }
	// Transfer the header out of the pool before exposing it to a frame.
	mut values := unsafe { pool.buffers[best].values }
	pool.buffers.delete(best)
	bytes := uint(values.cap) * uint(sizeof(Value))
	pool.bytes -= bytes
	if report_frame_pool_activity {
		pool.reuses++
		pool.reused_bytes += u64(bytes)
	}
	unsafe { values.len = int(count) }
	return values
}

pub struct FrameValuePoolActivity {
pub:
	reuses       u64
	reused_bytes u64
}

pub fn (vm &VM) frame_value_pool_activity() ?FrameValuePoolActivity {
	if !report_frame_pool_activity { return none }
	pool := &vm.interpreter_stack_.retired_values
	return FrameValuePoolActivity{
		reuses: pool.reuses
		reused_bytes: pool.reused_bytes
	}
}
