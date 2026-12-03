module libjs

import os

const disable_native_call_plans = os.getenv('VOX_LIBJS_NATIVE_CALL_PLANS') == '0'

@[inline]
fn use_native_call_plans() bool {
	return !disable_native_call_plans && !checked_interpreter_operands && use_native_dynamic_dispatch()
}

fn native_call_plan_operands(instruction Instruction, executable &Executable) ?[3]u32 {
	callee := instruction.lhs.slot(executable, 0, false) or { return none }
	receiver := instruction.rhs.slot(executable, 0, false) or { return none }
	dst := instruction.dst.slot(executable, 0, true) or { return none }
	return [callee, receiver, dst]!
}

fn native_call_plan_helper() string {
	layout := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	offset := uint(&layout.call_step) - uint(&layout)
	return 'typedef uint32_t (*PlannedCall)(void*,uint32_t,const uint32_t*);
static PlannedCall planned_call_reader(void *state) {
 PlannedCall fn; memcpy(&fn,(char*)state+${offset},sizeof(fn)); return fn;
}'
}

// The generated row resolves the three operands of a compiler-owned Call.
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
	callee := frame.checked_dispatch_value(unsafe { operands[0] })!
	if callee.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	receiver := frame.checked_dispatch_value(unsafe { operands[1] })!
	if receiver.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	result := vm.execute_call_instruction(instruction, executable, callee, receiver)!
	frame.store_dispatch_value(unsafe { operands[2] }, result)!
}
