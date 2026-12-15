module libjs

import os
import platform

const retired_frame_buffer_limit = 64
const retired_frame_buffer_budget = uint(512 * 1024)
const drop_retired_frame_buffers = os.getenv('VOX_LIBJS_DROP_RETIRED_FRAME_BUFFERS') != ''
// prealloc_discard_pages() returns nothing for smaller buffers.
const frame_buffer_page_release_bytes = uint(65536)
const drop_spare_frame_buffers = os.getenv('VOX_LIBJS_DROP_SPARE_FRAME_BUFFERS') != ''

struct FrameValueBuffer {
	values []Value
}

// Preallocated buffers can stay mapped after a frame drops them. Keep a
// bounded set of dead buffers for later frame allocation misses.
struct FrameValuePool {
mut:
	buffers      []FrameValueBuffer
	bytes        uint
	// Clean buffers that left `buffers`, too small to release their pages:
	// an intrusive list per exact capacity, linked through each first slot.
	spare        map[int]voidptr
	spare_bytes  u64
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
		pool.keep_or_release(oldest)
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
	if best < 0 { return pool.take_spare(count) }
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

// A clean buffer leaving the bounded list. The prealloc arena never reuses a
// dropped buffer, so keep one too small to release its pages for a later
// frame with the same capacity.
fn (mut pool FrameValuePool) keep_or_release(values []Value) {
	bytes := uint(values.cap) * uint(sizeof(Value))
	$if prealloc {
		// The collected heap reclaims a dropped buffer; a spare list would
		// only keep it alive.
		if platform.js_heap_owns(values.data) { return }
		if bytes >= sizeof(voidptr) && bytes < frame_buffer_page_release_bytes && !drop_spare_frame_buffers {
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			head := pool.spare[values.cap] or { unsafe { nil } }
			unsafe {
				*(&voidptr(values.data)) = head
			}
			pool.spare[values.cap] = values.data
			pool.spare_bytes += u64(bytes)
			return
		}
		unsafe { prealloc_discard_pages(values.data, bytes) }
	}
}

fn (mut pool FrameValuePool) take_spare(count u64) []Value {
	$if prealloc {
		capacity := context_value_capacity(int(count))
		if pool.spare.len == 0 || u64(capacity) < count { return []Value{} }
		head := pool.spare[capacity] or { return []Value{} }
		if head == unsafe { nil } { return []Value{} }
		bytes := uint(capacity) * uint(sizeof(Value))
		unsafe {
			pool.spare[capacity] = *(&voidptr(head))
			*(&voidptr(head)) = nil
		}
		pool.spare_bytes -= u64(bytes)
		if report_frame_pool_activity {
			pool.reuses++
			pool.reused_bytes += u64(bytes)
		}
		return unsafe { array{
			data:         head
			len:          int(count)
			cap:          capacity
			element_size: int(sizeof(Value))
		} }
	}
	return []Value{}
}

pub struct FrameValuePoolActivity {
pub:
	reuses       u64
	reused_bytes u64
	fast_frame_prefixes u64
	parked_hits u64
	parked_second_hits u64
	recycled_lookups u64
	recycled_hits u64
	recycled_slots_offered u64
}

pub fn (vm &VM) frame_value_pool_activity() ?FrameValuePoolActivity {
	if !report_frame_pool_activity { return none }
	pool := &vm.interpreter_stack_.retired_values
	return FrameValuePoolActivity{
		reuses: pool.reuses
		reused_bytes: pool.reused_bytes
		fast_frame_prefixes: vm.interpreter_stack_.fast_frame_prefixes
		parked_hits: vm.interpreter_stack_.parked_hits
		parked_second_hits: vm.interpreter_stack_.parked_second_hits
		recycled_lookups: vm.interpreter_stack_.recycled_pool_lookups
		recycled_hits: vm.interpreter_stack_.recycled_pool_hits
		recycled_slots_offered: vm.interpreter_stack_.recycled_pool_slots_offered
	}
}
