module libjs

import os

// Translated from LibJS/Runtime/InterpreterStack.{h,cpp}: a bump allocator for
// execution contexts with an 8 MiB budget. Upstream carves frames out of one
// mmap'd region; here each frame is a heap record and the stack accounts for
// the bytes upstream would have consumed, so exhaustion behaves the same.

pub const interpreter_stack_size = uint(8 * 1024 * 1024)
// Ladybird 82ba30cd14b4: an argument occupies at least one Value in a frame.
pub const maximum_argument_count = u64(interpreter_stack_size) / u64(sizeof(Value))
const direct_body_frame_release = os.getenv('VOX_LIBJS_DIRECT_BODY_FRAME_RELEASE') != '0'

pub struct InterpreterStack {
mut:
	call_argument_workspaces []&CallArgumentWorkspace
	call_argument_depth int
	contexts      []&ExecutionContext // Owned by this stack and never sliced.
	recycled      []RecycledFrame
	recycled_bytes uint
	// context_reuse.v: parked call_body() frames. A separate record keeps the
	// VM's later fields within short load offsets.
	parked &ParkedFrames = unsafe { nil }
	top_          uint
	limit         uint = interpreter_stack_size
	next_frame_id u64   = 1
	native_calls  []&NativeInvocation
	native_depth  int
	// native_call_frames.v: one argument-only frame per native nesting depth.
	native_frames      []&ExecutionContext
	native_frame_depth int
	// Cleared frames whose buffers have left the bounded layout pool.
	empty_frames []&ExecutionContext
	retired_values FrameValuePool
	reused_frame_records u64
	retired_frame_buffer_bytes u64
	direct_body_frame_releases u64
	bulk_cleared_native_arguments u64
	fast_frame_prefixes u64
	parked_hits u64
	parked_second_hits u64
	recycled_pool_lookups u64
	recycled_pool_hits u64
	recycled_pool_slots_offered u64
}

pub fn InterpreterStack.new() InterpreterStack {
	return InterpreterStack{
		parked: &ParkedFrames{}
	}
}

// top returns the current allocation mark.
pub fn (stack &InterpreterStack) top() uint {
	return stack.top_
}

pub fn (stack &InterpreterStack) depth() int {
	return stack.contexts.len
}

fn frame_size_in_bytes(tail_count u64) uint {
	alignment := uint(8)
	mut size := uint(sizeof(ExecutionContext)) + uint(tail_count) * uint(sizeof(Value))
	// Align up to alignof(ExecutionContext).
	size = (size + alignment - 1) & ~(alignment - 1)
	return size
}

pub fn (mut stack InterpreterStack) allocate(registers_and_locals_count u32, constants []Value, arguments_count u32) ?&ExecutionContext {
	tail_count := u64(registers_and_locals_count) + u64(constants.len) + u64(arguments_count)
	size := frame_size_in_bytes(tail_count)
	if size > stack.size_remaining() {
		return none
	}
	mut context := ExecutionContext.create(registers_and_locals_count, constants, arguments_count)
	stack.push_frame(mut context, size)
	return context
}

// Suspension snapshots already own their value storage. Charge the same stack
// space as a new frame before making the saved context active.
fn (mut stack InterpreterStack) attach_suspended_frame(mut context ExecutionContext, executable &Executable) bool {
	tail_count := u64(executable.registers_and_locals_count) + u64(executable.constants.len) + u64(context.argument_count)
	size := frame_size_in_bytes(tail_count)
	if context.stack_allocated || size > stack.size_remaining() {
		return false
	}
	stack.push_frame(mut context, size)
	return true
}

fn (mut stack InterpreterStack) push_frame(mut context ExecutionContext, size uint) {
	context.frame_id = stack.next_frame_id
	stack.next_frame_id++
	context.stack_offset = stack.top_
	context.stack_allocated = true
	stack.contexts << &context
	stack.top_ += size
}

// deallocate releases every frame allocated at or above the mark.
@[direct_array_access]
pub fn (mut stack InterpreterStack) deallocate(mark uint) {
	if mark > stack.top_ {
		panic('InterpreterStack.deallocate: mark ${mark} is above the top ${stack.top_}')
	}
	for stack.contexts.len > 0 {
		last := stack.contexts.len - 1
		mut released := stack.contexts[last]
		if released.stack_offset < mark { break }
		// A conservative collector also scans the array's unused capacity.
		unsafe {
			stack.contexts[last] = nil
			stack.contexts.len = last
		}
		released.stack_allocated = false
		stack.recycle_context(mut released)
	}
	stack.top_ = mark
}

// Calls normally return with their frame at the top. Keep the generic
// unwind for a call that left more than one frame at or above its mark.
@[inline]
fn (mut stack InterpreterStack) release_top_frame(mut context ExecutionContext, mark uint) bool {
	last := stack.contexts.len - 1
	if last < 0 || context.stack_offset != mark { return false }
	unsafe {
		mut frames := &voidptr(stack.contexts.data)
		if frames[last] != voidptr(context) { return false }
		// A conservative collector can scan the spare capacity.
		frames[last] = nil
		stack.contexts.len = last
	}
	context.stack_allocated = false
	stack.top_ = mark
	return true
}

@[inline]
fn (mut stack InterpreterStack) release_body_frame(mut context ExecutionContext, mark uint) {
	if direct_body_frame_release && stack.release_top_frame(mut context, mark) {
		if report_frame_pool_activity { stack.direct_body_frame_releases++ }
		stack.recycle_context(mut context)
	} else {
		stack.deallocate(mark)
	}
}

pub fn (mut stack InterpreterStack) deallocate_context(context &ExecutionContext) {
	if !context.stack_allocated {
		panic('InterpreterStack.deallocate_context: frame is not on the interpreter stack')
	}
	stack.deallocate(context.stack_offset)
}

pub fn (stack &InterpreterStack) is_exhausted() bool {
	return stack.top_ >= stack.limit
}

pub fn (stack &InterpreterStack) size_remaining() uint {
	return stack.limit - stack.top_
}
