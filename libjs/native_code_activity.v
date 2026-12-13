// SPDX-License-Identifier: BSD-2-Clause
module libjs

pub struct NativeFallbackActivity {
pub:
	opcode string
	steps  u64
}

// Count dispatches from compiled code into the shared opcode switch. Direct
// native operations and specialized callbacks have their own counters.
fn (tier &NativeTier) activity_snapshot() NativeCodeActivity {
	mut activity := tier.activity
	for index, steps in tier.generic_fallbacks {
		if steps == 0 { continue }
		opcode := unsafe { OpCode(index) }
		activity.generic_fallbacks << NativeFallbackActivity{opcode.str(), steps}
	}
	return activity
}

// Observe an explicitly instrumented native tier without resetting its
// counters or changing its execution policy. Timing runs leave this disabled.
pub fn (vm &VM) native_code_activity() ?NativeCodeActivity {
	tier := vm.native_tier or { return none }
	if !tier.diagnostics { return none }
	mut activity := tier.activity_snapshot()
	activity.reused_frame_records = vm.interpreter_stack_.reused_frame_records
	activity.direct_body_frame_releases = vm.interpreter_stack_.direct_body_frame_releases
	activity.bulk_cleared_native_arguments = vm.interpreter_stack_.bulk_cleared_native_arguments
	activity.retired_frame_buffer_bytes = vm.interpreter_stack_.retired_frame_buffer_bytes
	return activity
}
