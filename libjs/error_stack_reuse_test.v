// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn error_stack_reuse_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'error-stack-reuse.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100000})
}

fn test_error_stack_snapshot_survives_call_frame_reuse() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	error_stack_reuse_eval(mut vm, 'function capture() {\n return new Error("saved");\n}\nvar original = capture();')!

	diagnose_context_reuse_for_testing(true)
	defer { diagnose_context_reuse_for_testing(false) }
	error_stack_reuse_eval(mut vm, 'for (var i = 0; i < 192; ++i) capture();')!
	activity := diagnose_context_reuse_for_testing(false)
	if expose_error_stack_contexts {
		assert activity.exposed >= 192
	} else {
		assert activity.exposed == 0
		assert activity.reused >= 192
	}

	stack := error_stack_reuse_eval(mut vm, 'original.stack')!.as_string().str()
	assert stack.starts_with('Error: saved\n')
	assert stack.contains('capture (error-stack-reuse.js:2:')
}
