module libjs

import os

fn C.alloca(uint) voidptr

$if test {
	__global call_argument_workspaces_disabled bool
	pub fn set_call_argument_workspaces_for_testing(enabled bool) { call_argument_workspaces_disabled = !enabled }
}

fn use_call_argument_workspaces() bool {
	$if test { if call_argument_workspaces_disabled { return false } }
	return true
}

const call_argument_workspace_limit = 64
const call_argument_workspace_capacity = 8
const stack_argument_snapshots_enabled = os.getenv('VOX_LIBJS_STACK_ARGUMENT_SNAPSHOTS') != '0'
const single_call_argument_slot_enabled = os.getenv('VOX_LIBJS_SINGLE_CALL_ARGUMENT_SLOT') != '0'
const direct_two_call_arguments = os.getenv('VOX_LIBJS_DIRECT_TWO_CALL_ARGUMENTS') != '0'

@[heap]
struct CallArgumentWorkspace {
mut:
	// Keep the fixed-width slots with their owner. Borrowed argument views
	// use this storage only until the synchronous call returns.
	values [call_argument_workspace_capacity]Value = [call_argument_workspace_capacity]Value{init: js_undefined()}
}

fn (mut stack InterpreterStack) acquire_call_argument_workspace() &CallArgumentWorkspace {
	depth := stack.call_argument_depth
	buffer := if depth < call_argument_workspace_limit {
		if depth == stack.call_argument_workspaces.len {
			stack.call_argument_workspaces << &CallArgumentWorkspace{}
		}
		stack.call_argument_workspaces[depth]
	} else { &CallArgumentWorkspace{} }
	stack.call_argument_depth++
	return buffer
}

fn (mut stack InterpreterStack) release_call_argument_workspace(mut buffer CallArgumentWorkspace, count int) {
	if stack.call_argument_depth <= 0 { panic('Call argument workspace depth underflow') }
	stack.call_argument_depth--
	if stack.call_argument_depth < stack.call_argument_workspaces.len
		&& voidptr(stack.call_argument_workspaces[stack.call_argument_depth]) != voidptr(buffer) {
		panic('Call argument workspaces must be released in call order')
	}
	for index in 0 .. count { buffer.values[index] = js_undefined() }
}

fn (frame &ExecutionContext) adjacent_call_registers(executable &Executable, operands []Operand) ?[]Value {
	if frame.exposed || operands.len == 0 { return none }
	first := operands[0].raw
	end := u64(first) + u64(operands.len)
	// A register run stays in operand tag zero and inside the live frame.
	if end > 0x20000000 || end > executable.registers_and_locals_count
		|| end > u64(frame.values.len) { return none }
	values := unsafe { &Value(frame.values.data) }
	for index, operand in operands {
		slot := first + u32(index)
		if operand.raw != slot || unsafe { values[slot].is_special_empty_value() } {
			return none
		}
	}
	return unsafe { borrow_argument_values(&values[first], operands.len) }
}

@[inline]
@[direct_array_access]
fn (frame &ExecutionContext) single_call_argument(instruction &Instruction, executable &Executable, argument_start_plus_one u32) &Value {
	// The caller's live values also root its locals and constants. A
	// concrete callee copies its argument before it can expose the caller.
	slot := if argument_start_plus_one == 0 {
		executable.arguments_of(instruction.arguments)[0].validated_slot(executable)
	} else {
		argument_start_plus_one - 1
	}
	return unsafe { &(&Value(frame.values.data))[slot] }
}

@[inline]
fn (mut vm VM) execute_borrowed_single_argument(frame &ExecutionContext, instruction &Instruction, executable &Executable, target FunctionObject, receiver Value, argument_start_plus_one u32) !Value {
	argument := frame.single_call_argument(instruction, executable, argument_start_plus_one)
	if argument.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument')
	}
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.single_call_arguments_borrowed++ }
	}
	return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(argument, 1) })
}

// Concrete callees copy before author code runs. Empty calls need no backing
// storage, and adjacent registers can be read directly during the copy.
@[direct_array_access]
fn (mut vm VM) execute_reused_argument_call(instruction &Instruction, executable &Executable, target FunctionObject, receiver Value, argument_start_plus_one u32, argument_pair u32) !Value {
	count := int(instruction.arguments.len)
	if count < 0 || count > call_argument_workspace_capacity {
		return error('Call argument workspace count out of range')
	}
	if count == 0 {
		return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(nil, 0) })
	}
	frame := vm.current_context()
	if single_call_argument_slot_enabled && count == 1 && !checked_interpreter_operands && !frame.exposed {
		return vm.execute_borrowed_single_argument(frame, instruction, executable, target, receiver,
			argument_start_plus_one)
	}
	if argument_start_plus_one != 0 && count > 1 && native_call_argument_spans
		&& !checked_interpreter_operands && !frame.exposed {
		first := argument_start_plus_one - 1
		if u64(first) + u64(count) > u64(frame.values.len) {
			return error('Bytecode frame value index out of range')
		}
		start := unsafe { &Value(frame.values.data) + first }
		for index in 0 .. count {
			if unsafe { start[index] }.is_special_empty_value() {
				return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument')
			}
		}
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.native_call_argument_spans++ }
		}
		return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(start, count) })
	}
	if argument_pair != 0 && count == 2 && native_call_argument_pairs && stack_argument_snapshots_enabled
		&& !checked_interpreter_operands && !frame.exposed {
		first := (argument_pair & 0xffff) - 1
		second := (argument_pair >> 16) - 1
		if u64(first) >= u64(frame.values.len) || u64(second) >= u64(frame.values.len) {
			return error('Bytecode frame value index out of range')
		}
		values := unsafe { &Value(frame.values.data) }
		left, right := unsafe { values[first] }, unsafe { values[second] }
		if left.is_special_empty_value() || right.is_special_empty_value() {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument')
		}
		mut snapshot := unsafe { &Value(C.alloca(2 * uint(sizeof(Value)))) }
		unsafe {
			snapshot[0] = left
			snapshot[1] = right
		}
		if mut tier := vm.native_tier {
			if tier.diagnostics {
				tier.activity.argument_workspace_calls++
				tier.activity.stack_argument_snapshots++
				tier.activity.native_call_argument_pairs++
			}
		}
		return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(snapshot, 2) })
	}
	if count == 2 && argument_pair == 0 && direct_two_call_arguments && stack_argument_snapshots_enabled
		&& !checked_interpreter_operands && !frame.exposed {
		// Validation already checked the operand list and both frame slots.
		// These concrete callees copy before user code can expose the frame.
		operands := unsafe { &Operand(executable.argument_operands.data) + instruction.arguments.offset }
		first := unsafe { operands[0] }.validated_slot(executable)
		second := unsafe { operands[1] }.validated_slot(executable)
		values := unsafe { &Value(frame.values.data) }
		left, right := unsafe { values[first] }, unsafe { values[second] }
		if left.is_special_empty_value() || right.is_special_empty_value() {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument')
		}
		adjacent := second == first + 1
		if mut tier := vm.native_tier {
			if tier.diagnostics {
				tier.activity.direct_two_call_arguments++
				if !adjacent {
					tier.activity.argument_workspace_calls++
					tier.activity.stack_argument_snapshots++
				}
			}
		}
		if adjacent {
			return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(&values[first], 2) })
		}
		mut snapshot := unsafe { &Value(C.alloca(2 * uint(sizeof(Value)))) }
		unsafe {
			snapshot[0] = left
			snapshot[1] = right
		}
		return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(snapshot, 2) })
	}
	operands := executable.arguments_of(instruction.arguments)
	if arguments := frame.adjacent_call_registers(executable, operands) {
		return call_resolved_function(mut vm, target, receiver, arguments)
	}
	if stack_argument_snapshots_enabled && !checked_interpreter_operands && !frame.exposed {
		// All operands already live in the caller's rooted frame. A stack
		// snapshot supplies stable values until the callee copies them.
		// Taking the address of a V fixed array can promote it to the heap.
		mut snapshot := unsafe { &Value(C.alloca(call_argument_workspace_capacity * uint(sizeof(Value)))) }
		values := unsafe { &Value(frame.values.data) }
		for index, operand in operands {
			value := unsafe { values[operand.validated_slot(executable)] }
			if value.is_special_empty_value() {
				return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument')
			}
			unsafe { snapshot[index] = value }
		}
		if mut tier := vm.native_tier {
			if tier.diagnostics {
				tier.activity.argument_workspace_calls++
				tier.activity.stack_argument_snapshots++
			}
		}
		return call_resolved_function(mut vm, target, receiver, unsafe { borrow_argument_values(snapshot, count) })
	}
	mut stack := vm.interpreter_stack()
	mut buffer := stack.acquire_call_argument_workspace()
	defer { stack.release_call_argument_workspace(mut buffer, count) }
	// The count check bounds this copy by the fixed workspace capacity.
	for index, operand in operands {
		value := if checked_interpreter_operands {
			frame.checked_dispatch_value(operand.slot(executable, frame.argument_count, false)!)!
		} else {
			// run_executable() validated this executable for the frame.
			unsafe { (&Value(frame.values.data))[operand.validated_slot(executable)] }
		}
		if value.is_special_empty_value() { return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument') }
		buffer.values[index] = value
	}
	if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.argument_workspace_calls++ } }
	argument_values := unsafe { borrow_argument_values(&buffer.values[0], count) }
	return call_resolved_function(mut vm, target, receiver, argument_values)
}
