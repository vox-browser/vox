// SPDX-License-Identifier: BSD-2-Clause
module libjs

// Observe an explicitly instrumented native tier without resetting its
// counters or changing its execution policy. Timing runs leave this disabled.
pub fn (vm &VM) native_code_activity() ?NativeCodeActivity {
	tier := vm.native_tier or { return none }
	if !tier.diagnostics { return none }
	mut activity := tier.activity
	activity.reused_frame_records = vm.interpreter_stack_.reused_frame_records
	activity.retired_frame_buffer_bytes = vm.interpreter_stack_.retired_frame_buffer_bytes
	return activity
}
