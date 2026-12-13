module libjs

import os

const disable_native_call_plans = os.getenv('VOX_LIBJS_NATIVE_CALL_PLANS') == '0'
const direct_native_call_operands = os.getenv('VOX_LIBJS_NATIVE_DIRECT_CALL_OPERANDS') != '0'
const native_call_argument_spans = os.getenv('VOX_LIBJS_NATIVE_CALL_ARGUMENT_SPANS') != '0'
const native_call_argument_pairs = os.getenv('VOX_LIBJS_NATIVE_CALL_ARGUMENT_PAIRS') != '0'
const direct_native_call_argument_plans = os.getenv('VOX_LIBJS_DIRECT_NATIVE_CALL_ARGUMENT_PLANS') != '0'

@[inline]
fn use_native_call_plans() bool {
	return !disable_native_call_plans && !checked_interpreter_operands && use_native_dynamic_dispatch()
}

fn native_call_plan_operands(instruction Instruction, executable &Executable) ?[5]u32 {
	callee := instruction.lhs.slot(executable, 0, false) or { return none }
	receiver := instruction.rhs.slot(executable, 0, false) or { return none }
	dst := instruction.dst.slot(executable, 0, true) or { return none }
	span, pair := native_call_argument_plan(instruction.arguments, executable, direct_native_call_argument_plans)
	return [callee, receiver, dst, span, pair]!
}

fn native_call_argument_plan(arguments InstructionArguments, executable &Executable, direct bool) (u32, u32) {
	if !direct {
		span := native_call_argument_span(arguments, executable)
		pair := if span == 0 { native_call_argument_pair(arguments, executable) } else { u32(0) }
		return span, pair
	}
	if arguments.len == 0 || arguments.len > call_argument_workspace_capacity
		|| u64(arguments.offset) + u64(arguments.len) > u64(executable.argument_operands.len) {
		return 0, 0
	}
	// The range check covers each word. Resolve the first two slots once:
	// if a two-argument call is scattered, those same slots form its pair.
	operands := unsafe { &Operand(executable.argument_operands.data) + arguments.offset }
	first := unsafe { operands[0] }.slot(executable, 0, false) or { return 0, 0 }
	if arguments.len == 1 { return first + 1, 0 }
	second := unsafe { operands[1] }.slot(executable, 0, false) or { return 0, 0 }
	if u64(second) != u64(first) + 1 {
		if arguments.len == 2 && first < 0xffff && second < 0xffff {
			return 0, (first + 1) | ((second + 1) << 16)
		}
		return 0, 0
	}
	for index in 2 .. arguments.len {
		slot := unsafe { operands[index] }.slot(executable, 0, false) or { return 0, 0 }
		if u64(slot) != u64(first) + u64(index) { return 0, 0 }
	}
	return first + 1, 0
}

// The compiled row names the first slot of a contiguous small argument list.
// A zero leaves argument resolution to the regular call path.
fn native_call_argument_span(arguments InstructionArguments, executable &Executable) u32 {
	if arguments.len == 0 || arguments.len > call_argument_workspace_capacity
		|| u64(arguments.offset) + u64(arguments.len) > u64(executable.argument_operands.len) {
		return 0
	}
	operands := executable.arguments_of(arguments)
	first := operands[0].slot(executable, 0, false) or { return 0 }
	for index in 1 .. operands.len {
		slot := operands[index].slot(executable, 0, false) or { return 0 }
		if u64(slot) != u64(first) + u64(index) { return 0 }
	}
	return first + 1
}

// The spare call-row word holds two independently resolved slots. Encode
// each slot plus one so zero still selects ordinary operand resolution.
fn native_call_argument_pair(arguments InstructionArguments, executable &Executable) u32 {
	if arguments.len != 2 || u64(arguments.offset) + 2 > u64(executable.argument_operands.len) {
		return 0
	}
	operands := executable.arguments_of(arguments)
	first := operands[0].slot(executable, 0, false) or { return 0 }
	second := operands[1].slot(executable, 0, false) or { return 0 }
	if first >= 0xffff || second >= 0xffff { return 0 }
	return (first + 1) | ((second + 1) << 16)
}

fn native_call_plan_helper() string {
	layout := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	offset := uint(&layout.call_step) - uint(&layout)
	return 'typedef uint32_t (*PlannedCall)(void*,uint32_t,const uint32_t*);
static PlannedCall planned_call_reader(void *state) {
 PlannedCall fn; memcpy(&fn,(char*)state+${offset},sizeof(fn)); return fn;
}'
}

// The generated row resolves the operands of a compiler-owned Call.
// The ordinary call implementation still owns argument copying and dispatch.
fn native_planned_call(opaque voidptr, pc u32, operands &u32) u32 {
	mut invocation := unsafe { &NativeInvocation(opaque) }
	mut vm := invocation.vm
	mut frame := vm.current_context()
	frame.program_counter = pc
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.slow_steps++ }
	}
	vm.consume_execution_budget() or {
		invocation.failure = err
		return 0xffffffff
	}
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.direct_slow_steps++
			tier.activity.planned_call_steps++
		}
	}
	executable := invocation.executable
	instruction := unsafe { &Instruction(executable.instructions.data) + pc }
	vm.execute_planned_call(mut frame, instruction, executable, operands) or {
		if is_throw_completion(err) && vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
			return frame.program_counter
		}
		invocation.failure = err
		return 0xffffffff
	}
	frame.program_counter = pc + 1
	return pc + 1
}

@[inline]
fn (mut vm VM) execute_planned_call(mut frame ExecutionContext, instruction &Instruction, executable &Executable, operands &u32) ! {
	callee_slot := unsafe { operands[0] }
	receiver_slot := unsafe { operands[1] }
	length := u64(frame.values.len)
	mut callee := Value{}
	mut receiver := Value{}
	if direct_native_call_operands && u64(callee_slot) < length && u64(receiver_slot) < length {
		values := unsafe { &Value(frame.values.data) }
		callee = unsafe { values[callee_slot] }
		receiver = unsafe { values[receiver_slot] }
		if u64(callee.bits) == value_empty_bits || u64(receiver.bits) == value_empty_bits {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
		}
	} else {
		// An empty callee takes precedence over a missing receiver slot.
		callee = frame.checked_dispatch_value(callee_slot)!
		if callee.is_special_empty_value() {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
		}
		receiver = frame.checked_dispatch_value(receiver_slot)!
		if receiver.is_special_empty_value() {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
		}
	}
	result := vm.execute_call_instruction_with_argument_slot(instruction, executable, callee, receiver,
		unsafe { operands[3] }, unsafe { operands[4] })!
	// An embedder callback can replace the live frame buffer while calling.
	frame.store_dispatch_value(unsafe { operands[2] }, result)!
}
