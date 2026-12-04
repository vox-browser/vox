module libjs

fn (mut stack InterpreterStack) acquire_native_invocation(vm &VM, executable &Executable, compiler_owned bool, slots &OperandSlots) &NativeInvocation {
	if stack.native_depth == stack.native_calls.len {
		stack.native_calls << &NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	}
	invocation := stack.native_calls[stack.native_depth]
	// run_executable() verified the owner, layout and pointers already.
	unsafe {
		*invocation = NativeInvocation{
			vm: vm
			executable: executable
			property_read_step: native_property_callback(compiler_owned)
			property_length_step: voidptr(native_length_read)
			property_index_step: voidptr(native_index_read)
			primitive_type_names: if vm.native_type_names.len == 7 { vm.native_type_names.data } else { nil }
			binding_read_step: if compiler_owned && use_native_binding_reads() { voidptr(native_binding_read) } else { nil }
			call_step: if compiler_owned && use_native_call_plans() { voidptr(native_planned_call) } else { nil }
			operand_slots: slots
		}
	}
	stack.native_depth++
	return invocation
}

fn (mut stack InterpreterStack) release_native_invocation(invocation &NativeInvocation) {
	if stack.native_depth <= 0 || voidptr(stack.native_calls[stack.native_depth - 1]) != voidptr(invocation) {
		panic('Native invocation records must be released in call order')
	}
	stack.native_depth--
	// Do not keep the last source graph or thrown value alive between calls.
	unsafe { *invocation = NativeInvocation{ vm: nil, executable: nil } }
}

fn (mut vm VM) invoke_native_entry(entry NativeEntry, executable &Executable, fast_steps &u64, compiler_owned bool) !Value {
	mut frame := vm.current_context()
	// Generated code only uses its opaque callback state during this call,
	// including nested calls and exits at throws/await/yield. Reuse one stable
	// record per active native depth; nested entries get independent records.
	mut stack := vm.interpreter_stack()
	// Reuse a table the interpreter or cache already prepared. Native entries
	// without one do not pay to build it for an occasional VM fallback.
	slots := if !resolve_slow_operands && !checked_interpreter_operands && compiler_owned
		&& u64(frame.values.len) <= compact_operand_slot_count
		&& executable.operand_slots.len == executable.instructions.len {
		unsafe { &OperandSlots(executable.operand_slots.data) }
	} else { unsafe { &OperandSlots(nil) } }
	invocation := stack.acquire_native_invocation(&vm, executable, compiler_owned, slots)
	defer { stack.release_native_invocation(invocation) }
	// Compiled jumps and sequential helper calls stay inside the native entry.
	// Reenter here for a helper's exceptional transfer or slow branch. This
	// avoids a synthetic edge from every slow instruction to every entry label.
	for {
		next := entry(voidptr(invocation), frame.values.data, &vm.instruction_budget,
			u8(vm.instruction_budget_active), &frame.program_counter, native_slow_step, fast_steps,
			frame.argument_count)
		if next >= executable.bytecode_length { break }
		frame.program_counter = next
	}
	if failure := invocation.failure { return failure }
	if frame.program_counter == 0xfffffffe {
		frame.program_counter = executable.bytecode_length
		return vm.reg(register_return_value)
	}
	if invocation.ended { return vm.reg(register_return_value) }
	return vm.throw_error(.internal_error, 'Bytecode fell off the end without End')
}
