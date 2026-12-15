module libjs

import os

// Only private synchronous-call allocations enter this pool. Public frame and
// value-view APIs mark their frames exposed, preserving their existing lifetime.
const reusable_context_count_limit = 64
const reusable_context_bytes_limit = uint(1024 * 1024)

// call_body() frames are parked by body: two adjacent slots share a set,
// with the most recently returned frame first. A same-body hit needs no pool scan
// and finds the body's constants still in place.
const fast_frame_prefix = os.getenv('VOX_LIBJS_FAST_FRAME_PREFIX') != '0'
const paired_frame_slots = os.getenv('VOX_LIBJS_PAIRED_FRAME_SLOTS') != '0'
const parked_frame_slots = 256
const parked_frame_bytes_limit = uint(64 * 1024)

// Same-binary control: every frame goes through the general pool.
const pooled_frames_only = os.getenv('VOX_LIBJS_POOLED_FRAMES_ONLY') != ''
const drop_evicted_frame_records = os.getenv('VOX_LIBJS_DROP_EVICTED_FRAME_RECORDS') != ''
const direct_recycled_frame_removal = os.getenv('VOX_LIBJS_DIRECT_RECYCLED_FRAME_REMOVAL') != '0'
const recycled_capacity_distance = os.getenv('VOX_LIBJS_RECYCLED_CAPACITY_DISTANCE') != '0'
const inline_recycled_frame_capacity = os.getenv('VOX_LIBJS_INLINE_RECYCLED_FRAME_CAPACITY') != '0'
const report_frame_pool_activity = os.getenv('VOX_LIBJS_NATIVE_DIAGNOSTICS') == '1'

// A frame's backing capacity stays fixed while the pool owns it.
struct RecycledFrame {
	context &ExecutionContext = unsafe { nil }
	capacity u64
}

@[inline]
fn use_parked_frames() bool {
	$if test { if parked_frames_disabled_for_test { return false } }
	return !pooled_frames_only && use_context_reuse()
}

@[heap]
struct ParkedFrames {
mut:
	frames [parked_frame_slots]voidptr
	owners [parked_frame_slots]voidptr
}

@[inline]
fn parked_frame_slot(executable voidptr) int {
	key := u64(executable)
	slot := int(((key >> 4) ^ (key >> 12)) & u64(parked_frame_slots - 1))
	return if paired_frame_slots { slot & ~1 } else { slot }
}

// parked_frame_slot() masks every slot below parked_frame_slots, so the call
// paths index the fixed tables without a bounds-check call.
@[inline]
fn (parked &ParkedFrames) frame_at(slot int) voidptr {
	return unsafe { (&voidptr(&parked.frames[0]))[slot] }
}

@[inline]
fn (parked &ParkedFrames) owner_at(slot int) voidptr {
	return unsafe { (&voidptr(&parked.owners[0]))[slot] }
}

@[inline]
fn (mut parked ParkedFrames) set_slot(slot int, frame voidptr, owner voidptr) {
	unsafe {
		(&voidptr(&parked.frames[0]))[slot] = frame
		(&voidptr(&parked.owners[0]))[slot] = owner
	}
}

// The first slot can be vacant while a caller is active. In particular,
// a recursive return can replace a frame of the same owner in either slot.
// Return only the displaced frame to the general pool.
@[inline]
fn (mut parked ParkedFrames) put_frame(owner voidptr, frame voidptr) voidptr {
	slot := parked_frame_slot(owner)
	first := parked.frame_at(slot)
	first_owner := parked.owner_at(slot)
	mut displaced := first
	if paired_frame_slots && first_owner != owner {
		second := slot + 1
		if first != unsafe { nil } || parked.owner_at(second) == owner {
			displaced = parked.frame_at(second)
			parked.set_slot(second, first, first_owner)
		}
	}
	parked.set_slot(slot, frame, owner)
	return displaced
}

pub struct ContextReuseActivity {
pub:
	reused    u64
	allocated u64
	exposed   u64
	direct_initializations u64
	direct_argument_values u64
}

$if test {
	__global context_reuse_disabled_for_test bool
	__global context_reuse_diagnostic_for_test bool
	__global contexts_reused_for_test u64
	__global contexts_allocated_for_test u64
	__global contexts_exposed_for_test u64
	__global direct_context_initialization_disabled bool
	__global contexts_initialized_directly_for_test u64
	__global parked_frames_disabled_for_test bool
	__global parked_frame_hits_for_test u64
	pub fn set_parked_frames_for_testing(enabled bool) { parked_frames_disabled_for_test = !enabled }
	pub fn parked_frame_hits_for_testing() u64 {
		hits := parked_frame_hits_for_test
		parked_frame_hits_for_test = 0
		return hits
	}
	pub fn set_direct_context_initialization_for_testing(enabled bool) {
		direct_context_initialization_disabled = !enabled
	}
	pub fn set_context_reuse_for_testing(enabled bool) {
		context_reuse_disabled_for_test = !enabled
	}
	pub fn diagnose_context_reuse_for_testing(enabled bool) ContextReuseActivity {
		previous := ContextReuseActivity{contexts_reused_for_test, contexts_allocated_for_test, contexts_exposed_for_test, contexts_initialized_directly_for_test, directly_copied_argument_values}
		contexts_reused_for_test = 0
		contexts_allocated_for_test = 0
		contexts_exposed_for_test = 0
		contexts_initialized_directly_for_test = 0
		directly_copied_argument_values = 0
		context_reuse_diagnostic_for_test = enabled
		return previous
	}
}

fn use_direct_context_initialization() bool {
	$if test { if direct_context_initialization_disabled { return false } }
	return true
}

// The pool has already checked the complete value count. Check the prefix once
// before using typed stores, and copy nonoverlapping constants as one block.
// Aliased constants retain the original reserved-reset/forward-copy ordering.
@[inline]
fn (mut context ExecutionContext) initialize_reused_values(registers u32, constants []Value) bool {
	if constants.len < 0 || context.values.len < 0
		|| u64(registers) + u64(constants.len) > u64(context.values.len) { return false }
	// A shorter previous register prefix can leave held constants inside
	// the new reserved registers. Release them before writing empty values.
	replace_constants := constants.len > 0 && !context.held.holds(constants, registers, context.values.data)
	if replace_constants { context.release_held_constants() }
	reserved := if registers < reserved_register_count { registers } else { reserved_register_count }
	empty := js_special_empty_value()
	unsafe {
		mut values := &Value(context.values.data)
		for slot in 0 .. int(reserved) { values[slot] = empty }
	}
	if replace_constants {
		context.held = HeldConstants{
			constants: constants.data
			start:     registers
			count:     u32(constants.len)
			storage:   context.values.data
		}
		copy_frame_constants(context.values, registers, constants)
	}
	return true
}

// The callers have bounded the destination span. When a view aliases its
// destination, retain the frame initializer's forward-copy semantics.
@[inline]
fn copy_frame_constants(values []Value, start u32, constants []Value) {
	if constants.len == 0 { return }
	unsafe {
		mut target := &Value(values.data) + start
		source := &Value(constants.data)
		bytes := uint(constants.len) * uint(sizeof(Value))
		if uint(source) + bytes <= uint(target) || uint(target) + bytes <= uint(source) {
			vmemcpy(target, source, int(bytes))
		} else {
			for slot in 0 .. constants.len { target[slot] = source[slot] }
		}
	}
}

fn use_context_reuse() bool {
	$if test {
		if context_reuse_disabled_for_test || rounded_context_capacity_for_test { return false }
	}
	return true
}

fn expose_execution_context(context &ExecutionContext) {
	mut current := ?&ExecutionContext(context)
	for {
		frame := current or { break }
		expose_call_environment(frame)
		mut owner := unsafe { &ExecutionContext(frame) }
		if owner.exposed { break }
		owner.exposed = true
		current = owner.caller_frame
	}
}

// Constant operands are never written (Operand.slot() rejects them as
// destinations), and the executable keeps its constants alive, so a pooled
// frame may keep them in place for its next call of the same body.
struct HeldConstants {
	constants voidptr
	start     u32
	count     u32
	storage   voidptr
}

@[inline]
fn (held HeldConstants) holds(constants []Value, start u32, storage voidptr) bool {
	return held.constants == constants.data && held.start == start && held.count == u32(constants.len)
		&& held.storage == storage
}

// A frame reused by another body (or without constants) must not show the
// previous body's constants in its registers or arguments.
fn (mut context ExecutionContext) release_held_constants() {
	held := context.held
	if held.count != 0 && held.storage == context.values.data
		&& u64(held.start) + u64(held.count) <= u64(context.values.cap) {
		clear_frame_value_span(context.values.data, int(held.start), int(held.count))
	}
	context.held = HeldConstants{}
}

@[direct_array_access]
fn (mut context ExecutionContext) clear_for_reuse(recyclable_environment ?&FunctionEnvironment) {
	// The loop is bounded by this array's own length; no user code runs here.
	mut held := context.held
	if held.storage != context.values.data || u64(held.start) + u64(held.count) > u64(context.values.len) {
		held = HeldConstants{}
	}
	if use_direct_frame_clears() {
		context.clear_reused_values_around(held)
	} else {
		for index in 0 .. context.values.len { context.values[index] = js_undefined() }
		held = HeldConstants{}
	}
	values := context.values
	environment := recycle_call_environment(if reuse_call_environment_recycle_decision {
		recyclable_environment
	} else {
		context.recyclable_call_environment()
	})
	unsafe { *context = ExecutionContext{ values: values, reusable: true, cached_call_environment: environment, held: held } }
}

@[inline]
fn (mut context ExecutionContext) initialize_recycled_prefix(registers u32, constants []Value) {
	if constants.len == 0 { context.release_held_constants() }
	if use_direct_context_initialization() && context.initialize_reused_values(registers, constants) {
		$if test { if context_reuse_diagnostic_for_test { contexts_initialized_directly_for_test++ } }
	} else {
		context.release_held_constants()
		for slot in 0 .. int(if registers < reserved_register_count {
			registers
		} else {
			reserved_register_count
		}) {
			context.values[slot] = js_special_empty_value()
		}
		for slot, value in constants { context.values[int(registers) + slot] = value }
	}
}

fn (mut stack InterpreterStack) allocate_reusable(registers u32, constants []Value, arguments u32) ?&ExecutionContext {
	if !use_context_reuse() { return stack.allocate(registers, constants, arguments) }
	count := u64(registers) + u64(constants.len) + arguments
	size := frame_size_in_bytes(count)
	new_top := stack.top_ + size
	if new_top > stack.limit { return none }
	index := stack.find_recycled_context(count)
	if report_frame_pool_activity {
		stack.recycled_pool_lookups++
		stack.recycled_pool_slots_offered += u64(stack.recycled.len)
		if index >= 0 { stack.recycled_pool_hits++ }
	}
	if index >= 0 {
		mut context := stack.take_recycled_context(index)
		stack.recycled_bytes -= context.recycled_context_bytes()
		unsafe { context.values.len = int(count) }
		context.argument_count = arguments
		context.initialize_recycled_prefix(registers, constants)
		context.frame_id = stack.next_frame_id
		stack.next_frame_id++
		context.stack_offset = stack.top_
		context.stack_allocated = true
		push_within_capacity(mut stack.contexts, context)
		stack.top_ = new_top
		$if test {
			if context_reuse_diagnostic_for_test { contexts_reused_for_test++ }
		}
		return context
	}
	mut context := if stack.empty_frames.len > 0 {
		mut frame := stack.empty_frames.last()
		stack.empty_frames.delete_last()
		if report_frame_pool_activity { stack.reused_frame_records++ }
		frame
	} else {
		&ExecutionContext{}
	}
	values := stack.retired_values.take(count)
	context.initialize_values(registers, constants, arguments, values)
	stack.push_frame(mut context, size)
	context.reusable = true
	$if test {
		if context_reuse_diagnostic_for_test { contexts_allocated_for_test++ }
	}
	return context
}

// allocate_body_frame has already bounded registers + constants + arguments
// against the parked buffer. A full prefix and unchanged constant span need
// only the fixed reserved stores. A different layout takes the general path.
@[inline]
fn (mut context ExecutionContext) initialize_parked_prefix(registers u32, constants []Value) bool {
	if registers < reserved_register_count { return false }
	if constants.len == 0 {
		if context.held.count != 0 { return false }
	} else if !context.held.holds(constants, registers, context.values.data) {
		return false
	}
	empty := js_special_empty_value()
	unsafe {
		mut values := &Value(context.values.data)
		for slot in 0 .. int(reserved_register_count) { values[slot] = empty }
	}
	return true
}

// call_body()'s frame: the body's parked frame when it fits, else the pool.
// Calling the same functions again and again is the common case, and a pool
// holding many layouts made every call scan it for a fit.
fn (mut stack InterpreterStack) allocate_body_frame(executable &Executable, arguments u32) ?&ExecutionContext {
	registers := executable.registers_and_locals_count
	if use_parked_frames() && stack.parked != unsafe { nil } {
		mut parked := stack.parked
		mut parked_slot := parked_frame_slot(executable)
		if paired_frame_slots && parked.owner_at(parked_slot) != voidptr(executable) {
			parked_slot++
		}
		if parked.owner_at(parked_slot) == voidptr(executable) {
			mut context := unsafe { &ExecutionContext(parked.frame_at(parked_slot)) }
			count := u64(registers) + u64(executable.constants.len) + arguments
			capacity := u64(context.values.cap)
			new_top := stack.top_ + frame_size_in_bytes(count)
			// The pool's best-fit bound: at most a quarter spare.
			if capacity >= count && capacity < count + count / 4 + 1 && new_top <= stack.limit {
				parked.set_slot(parked_slot, unsafe { nil }, unsafe { nil })
				$if test { parked_frame_hits_for_test++ }
				if report_frame_pool_activity {
					stack.parked_hits++
					if paired_frame_slots && parked_slot % 2 == 1 { stack.parked_second_hits++ }
				}
				// allocate_reusable()'s reuse of a cleared record. The body's
				// constants are normally still held in place from its last call.
				constants := executable.constants
				unsafe { context.values.len = int(count) }
				context.argument_count = arguments
				if fast_frame_prefix && use_direct_context_initialization()
					&& context.initialize_parked_prefix(registers, constants) {
					if report_frame_pool_activity { stack.fast_frame_prefixes++ }
					$if test { if context_reuse_diagnostic_for_test { contexts_initialized_directly_for_test++ } }
				} else {
					context.initialize_recycled_prefix(registers, constants)
				}
				context.frame_id = stack.next_frame_id
				stack.next_frame_id++
				context.stack_offset = stack.top_
				context.stack_allocated = true
				push_within_capacity(mut stack.contexts, context)
				stack.top_ = new_top
				$if test {
					if context_reuse_diagnostic_for_test { contexts_reused_for_test++ }
				}
				return context
			}
		}
	}
	return stack.allocate_reusable(registers, executable.constants, arguments)
}

@[direct_array_access]
fn (stack &InterpreterStack) find_recycled_context(count u64) int {
	if !recycled_capacity_distance || !inline_recycled_frame_capacity {
		return stack.find_recycled_context_through_frame(count)
	}
	mut best := -1
	// Unsigned subtraction rejects undersized frames. Allow no more than
	// 25% spare capacity and keep the newest frame on equal fits.
	mut best_excess := count / 4 + 1
	for index := stack.recycled.len - 1; index >= 0; index-- {
		excess := stack.recycled[index].capacity - count
		if excess == 0 { return index }
		if excess < best_excess {
			best = index
			best_excess = excess
		}
	}
	return best
}

@[direct_array_access]
fn (stack &InterpreterStack) find_recycled_context_through_frame(count u64) int {
	mut best := -1
	if recycled_capacity_distance {
		mut best_excess := count / 4 + 1
		for index := stack.recycled.len - 1; index >= 0; index-- {
			excess := u64(stack.recycled[index].context.values.cap) - count
			if excess == 0 { return index }
			if excess < best_excess {
				best = index
				best_excess = excess
			}
		}
		return best
	}
	mut best_capacity := count + count / 4 + 1
	for index := stack.recycled.len - 1; index >= 0; index-- {
		capacity := u64(stack.recycled[index].context.values.cap)
		if capacity == count { return index }
		if capacity > count && capacity < best_capacity {
			best = index
			best_capacity = capacity
		}
	}
	return best
}

// The private pool is never sliced. Both the lookup and the eviction caller
// provide a live index. Shift the suffix to preserve newest-first selection
// and oldest-first eviction, and clear the pointer in the spare capacity.
@[inline]
fn (mut stack InterpreterStack) take_recycled_context(index int) &ExecutionContext {
	last := stack.recycled.len - 1
	if !direct_recycled_frame_removal {
		if index == last { return pop_last(mut stack.recycled, 'empty context pool').context }
		context := stack.recycled[index].context
		stack.recycled.delete(index)
		return context
	}
	unsafe {
		mut frames := &RecycledFrame(stack.recycled.data)
		context := frames[index].context
		if index < last {
			vmemmove(frames + index, frames + index + 1, (last - index) * int(sizeof(RecycledFrame)))
		}
		frames[last] = RecycledFrame{}
		stack.recycled.len = last
		return context
	}
}

fn (mut stack InterpreterStack) recycle_context(mut context ExecutionContext) {
	if !use_context_reuse() || !context.reusable { return }
	if context.exposed {
		$if test {
			if context_reuse_diagnostic_for_test { contexts_exposed_for_test++ }
		}
		return
	}
	// Suspensions own saved copies, and inline linkage is kept on the ordinary
	// allocator. Do not retain an oversized buffer or an unbounded free list.
	if context.async_execution != none || context.generator_execution != none || context.caller_frame != none {
		return
	}
	// Frame release runs no script between budgeting storage and clearing it.
	// Both steps can use the same decision about the cached environment.
	recyclable_environment := context.recyclable_call_environment()
	environment_bytes := if environment := recyclable_environment { environment.call_environment_bytes() } else { uint(0) }
	size := frame_size_in_bytes(u64(context.values.cap)) + environment_bytes
	if size > reusable_context_bytes_limit {
		stack.retire_private_frame(mut context)
		return
	}
	if use_parked_frames() && size <= parked_frame_bytes_limit && stack.parked != unsafe { nil } {
		if owner := context.executable {
			// Park it for the body's next call; a different body's frame in
			// the slot moves to the pool.
			mut parked := stack.parked
			context.clear_for_reuse(recyclable_environment)
			displaced := parked.put_frame(voidptr(owner), voidptr(&context))
			if displaced != unsafe { nil } {
				mut previous := unsafe { &ExecutionContext(displaced) }
				stack.pool_cleared_context(mut previous, previous.recycled_context_bytes())
			}
			return
		}
	}
	// pool_cleared_context(), kept inline on the pool's path.
	for stack.recycled.len >= reusable_context_count_limit
		|| stack.recycled_bytes + size > reusable_context_bytes_limit {
		stack.evict_recycled_context()
	}
	context.clear_for_reuse(recyclable_environment)
	push_within_capacity(mut stack.recycled, RecycledFrame{context: &context, capacity: u64(context.values.cap)})
	stack.recycled_bytes += size
}

// Admit new layouts when the pool is full instead of keeping a permanent set
// of cold layouts. Every evicted record is already cleared/unexposed.
fn (mut stack InterpreterStack) pool_cleared_context(mut context ExecutionContext, size uint) {
	for stack.recycled.len >= reusable_context_count_limit
		|| stack.recycled_bytes + size > reusable_context_bytes_limit {
		stack.evict_recycled_context()
	}
	push_within_capacity(mut stack.recycled, RecycledFrame{context: &context, capacity: u64(context.values.cap)})
	stack.recycled_bytes += size
}

@[inline]
fn (mut stack InterpreterStack) evict_recycled_context() {
	mut oldest := stack.take_recycled_context(0)
	stack.recycled_bytes -= oldest.recycled_context_bytes()
	stack.retire_private_frame(mut oldest)
}

fn (mut stack InterpreterStack) retire_private_frame(mut context ExecutionContext) {
	if drop_evicted_frame_records { return }

	// Only unexposed, synchronous frames reach this path. Every native
	// call has returned and no public value view can still borrow the buffer.
	$if prealloc {
		bytes := uint(context.values.cap) * uint(sizeof(Value))
		if !stack.retired_values.retain(context.values) {
			unsafe { prealloc_discard_pages(context.values.data, bytes) }
		}
		if report_frame_pool_activity { stack.retired_frame_buffer_bytes += u64(bytes) }
	}
	if stack.empty_frames.len >= reusable_context_count_limit { return }
	unsafe { *context = ExecutionContext{ reusable: true } }
	push_within_capacity(mut stack.empty_frames, &context)
}

// The parked frames (allocate_body_frame()), for root walks.
fn (stack &InterpreterStack) parked_contexts() []&ExecutionContext {
	mut contexts := []&ExecutionContext{}
	if stack.parked == unsafe { nil } { return contexts }
	for slot in 0 .. parked_frame_slots {
		frame := stack.parked.frames[slot]
		if frame != unsafe { nil } { contexts << unsafe { &ExecutionContext(frame) } }
	}
	return contexts
}
