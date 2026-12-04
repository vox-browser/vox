module libjs

import os

const direct_native_invocation_records = os.getenv('VOX_LIBJS_DIRECT_NATIVE_INVOCATION') != '0'
const specialize_native_limited_runner = os.getenv('VOX_LIBJS_SPECIALIZE_LIMITED_RUNNER') != '0'

// The depth check or growth of the pool bounds both accesses to its records.
@[inline]
fn (stack &InterpreterStack) native_invocation_at(index int) &NativeInvocation {
	if !direct_native_invocation_records { return stack.native_calls[index] }
	return unsafe { &NativeInvocation((&voidptr(stack.native_calls.data))[index]) }
}

fn (mut stack InterpreterStack) acquire_native_invocation(vm &VM, executable &Executable, compiler_owned bool, slots &OperandSlots) &NativeInvocation {
	depth := stack.native_depth
	if u64(depth) >= u64(stack.native_calls.len) {
		if depth != stack.native_calls.len { panic('Native invocation depth is outside its pool') }
		push_within_capacity(mut stack.native_calls, &NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }})
	}
	invocation := stack.native_invocation_at(depth)
	packed_indices := compiler_owned && native_packed_index_reads && !check_native_property_plans
		&& !checked_interpreter_operands && use_native_indices() && use_native_property_reads()
		&& use_direct_property_reads()
	packed_names := compiler_owned && native_packed_named_reads && !check_native_property_plans
		&& !checked_interpreter_operands && use_native_property_reads() && use_native_dynamic_dispatch()
		&& native_shaped_string_reads && native_direct_property_operands && use_direct_property_reads()
		&& use_wide_property_hints() && use_compact_reference_reads() && use_primitive_property_keys()
	mut property_activity := &NativeCodeActivity(unsafe { nil })
	if packed_indices || packed_names {
		if tier := vm.native_tier {
			if tier.diagnostics { property_activity = &tier.activity }
		}
	}
	// run_executable() verified the owner, layout and pointers already.
	unsafe {
		*invocation = NativeInvocation{
			vm: vm
			executable: executable
			property_read_step: native_property_callback(compiler_owned)
			property_length_step: native_length_callback(compiler_owned)
			property_index_step: voidptr(native_index_read)
			primitive_type_names: if vm.native_type_names.len == 7 { vm.native_type_names.data } else { nil }
			binding_read_step: native_binding_callback(vm, compiler_owned)
			call_step: if compiler_owned && use_native_call_plans() { voidptr(native_planned_call) } else { nil }
			operand_slots: slots
			packed_index_exotic_slots: if packed_indices { empty_exotic_object_slots } else { nil }
			packed_property_activity: property_activity
			packed_named_exotic_slots: if packed_names { empty_exotic_object_slots } else { nil }
			packed_computed_names: packed_names && native_packed_computed_names
		}
	}
	stack.native_depth = depth + 1
	return invocation
}

fn (mut stack InterpreterStack) release_native_invocation(invocation &NativeInvocation) {
	index := stack.native_depth - 1
	if u64(index) >= u64(stack.native_calls.len) || voidptr(stack.native_invocation_at(index)) != voidptr(invocation) {
		panic('Native invocation records must be released in call order')
	}
	stack.native_depth = index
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
		mut budget_mode := u8(vm.instruction_budget_active)
		$if macos && arm64 {
			if specialize_native_limited_runner && budget_mode != 0 && fast_steps == unsafe { nil } {
				// Ordinary generated functions use any nonzero mode as a limit.
				// The packaged runner can also specialize away its step counter.
				budget_mode = native_limited_without_counters
			}
		}
		next := entry(voidptr(invocation), frame.values.data, &vm.instruction_budget,
			budget_mode, &frame.program_counter, native_slow_step, fast_steps,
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
