module libjs

import os

// A function body with a memoized native entry, called while another body is
// running, enters its compiled code directly. run_executable()'s outermost-
// entry work (budget ownership, heap entry, promise jobs while unwinding) does
// not apply to such a nested entry, and the memo replaces the entry lookup.
// VOX_LIBJS_DIRECT_NATIVE_BODY_ENTRY=0 sends every body through run_executable.
const direct_native_body_entry = os.getenv('VOX_LIBJS_DIRECT_NATIVE_BODY_ENTRY') != '0'

$if test {
	__global direct_native_body_entries_for_test u64
}

// The entry for a nested ordinary body, or nil when it must use run_executable.
@[inline]
fn (vm &VM) direct_native_body(executable &Executable, frame &ExecutionContext) voidptr {
	if !direct_native_body_entry || vm.run_executable_depth == 0 || enter_every_frame_heap {
		return unsafe { nil }
	}
	tier := vm.native_tier or { return unsafe { nil } }
	entry := tier.memoized_native_entry(executable)
	if entry == unsafe { nil } { return unsafe { nil } }
	// Only a compiler-vouched layout skips the full validation pass.
	$if test {
		if compiler_validation_disabled { return unsafe { nil } }
	}
	if !vm.memo_still_vouched(executable, frame.argument_count) { return unsafe { nil } }
	return entry
}

// run_executable() for a nested body whose entry direct_native_body() returned:
// the same frame checks, context and state restoration, startup metering and
// native invocation.
fn (mut vm VM) run_native_body(mut frame ExecutionContext, executable &Executable, entry voidptr) !Value {
	$if test {
		vm.profile_executable_for_testing(executable, &frame)
		direct_native_body_entries_for_test++
	}
	if executable.bytecode_length == 0 { return error('Entry point out of range') }
	required := u64(executable.registers_and_locals_count) + u64(executable.constants.len) +
		frame.argument_count
	if u64(frame.values.len) != required {
		return error('Frame does not match executable value layout')
	}
	if frame.caller_frame != none { return error('Inline calls are not translated yet') }
	context_count := vm.execution_context_stack_.len
	if context_count == 0
		|| unsafe { (&voidptr(vm.execution_context_stack_.data))[context_count - 1] } != voidptr(&frame) {
		return error('Executable frame must be pushed on the VM context stack')
	}
	previous_context := vm.running_execution_context_
	previous_environment := frame.lexical_environment
	previous_private_environment := frame.private_environment
	previous_scope_depth := frame.lexical_scope_depth
	if !frame.async_resuming && !frame.generator_resuming { frame.lexical_scope_depth = 0 }
	vm.running_execution_context_ = &frame
	vm.run_executable_depth++
	frame.executable = executable
	frame.program_counter = 0
	if frame.values.len >= int(reserved_register_count) {
		unsafe {
			mut registers := &Value(frame.values.data)
			empty := Value{bits: voidptr(value_empty_bits)}
			registers[register_exception] = empty
			registers[register_return_value] = empty
			if u64(registers[register_this_value].bits) == value_empty_bits {
				registers[register_this_value] = frame.this_value or { empty }
			}
		}
	} else {
		vm.set_reg(register_exception, js_special_empty_value())
		vm.set_reg(register_return_value, js_special_empty_value())
		if vm.reg(register_this_value).is_special_empty_value() {
			vm.set_reg(register_this_value, frame.this_value or { js_special_empty_value() })
		}
	}
	defer {
		frame.lexical_environment = previous_environment
		frame.private_environment = previous_private_environment
		frame.lexical_scope_depth = previous_scope_depth
		vm.run_executable_depth--
		vm.running_execution_context_ = previous_context
	}
	mut tier := vm.native_tier or { return error('Native tier closed during entry') }
	startup_work := vm.begin_native_startup_work(tier)
	defer {
		if startup_work.tier != unsafe { nil } {
			vm.finish_native_startup_work(startup_work, executable)
		}
	}
	mut fast_steps := &u64(unsafe { nil })
	if tier.diagnostics {
		tier.activity.entries++
		tier.activity.entry_cache_hits++
		fast_steps = &tier.activity.fast_steps
	}
	return vm.invoke_native_entry(unsafe { NativeEntry(entry) }, executable, fast_steps, true)
}
