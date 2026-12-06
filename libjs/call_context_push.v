module libjs

import os

const direct_call_context_push = os.getenv('VOX_LIBJS_DIRECT_CALL_CONTEXT_PUSH') != '0'
const report_call_context_pushes = os.getenv('VOX_LIBJS_CALL_CONTEXT_PUSH_DIAGNOSTICS') == '1'

// Allocation already laid out the trailing arguments. Copy the common one-
// and two-value cases directly before the frame can be observed by a callee.
@[inline]
fn (mut frame ExecutionContext) copy_prepared_call_arguments(arguments []Value) {
	if !direct_call_context_push || !fast_call_argument_access || !use_direct_call_arguments()
		|| arguments.len > 2 {
		frame.copy_call_arguments(arguments)
		return
	}
	if arguments.len == 0 { return }
	unsafe {
		mut target := &Value(frame.values.data) + frame.values.len - int(frame.argument_count)
		source := &Value(arguments.data)
		target[0] = source[0]
		if arguments.len == 2 { target[1] = source[1] }
	}
	$if test {
		if context_reuse_diagnostic_for_test { directly_copied_argument_values += u64(arguments.len) }
	}
}

// Function call entry owns a new or cleared frame with no inline linkage.
// Its call environment has already been installed or copied from the caller.
// Generic execution-context entry still establishes both of those invariants.
@[inline]
fn (mut vm VM) push_prepared_call_context(mut frame ExecutionContext) ! {
	if !direct_call_context_push {
		vm.push_execution_context_checked(mut frame)!
		return
	}
	if vm.did_reach_stack_space_limit() {
		return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
	}
	push_within_capacity(mut vm.execution_context_stack_, &frame)
	push_within_capacity(mut vm.execution_context_stack_previous_running_contexts,
		vm.running_execution_context_)
	vm.running_execution_context_ = &frame
	if report_call_context_pushes {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.prepared_call_context_pushes++ }
		}
	}
}
