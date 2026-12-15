module libjs

import os

const repeat_call_resolution = os.getenv('VOX_REPEAT_CALL_RESOLUTION') == '1'
const trace_call_resolution = os.getenv('VOX_TRACE_CALL_RESOLUTION') == '1'

$if test {
	__global call_argument_forwarding_disabled bool
	pub fn set_call_argument_forwarding_for_testing(enabled bool) {
		call_argument_forwarding_disabled = !enabled
	}
}

// Function.prototype.call's frame owns this tail for the entire synchronous
// call. Only the existing concrete copying callees may borrow it; custom,
// proxy, bound and suspending implementations retain the owning-slice path.
fn (mut vm VM) forwarded_call_arguments(object &Object, target FunctionObject) ?[]Value {
	$if test { if call_argument_forwarding_disabled { return none } }
	frame := vm.current_context()
	count := int(frame.argument_count)
	if count <= 1 || count > frame.values.len { return none }
	if repeat_call_resolution {
		if !can_borrow_call_arguments(Value.from_object(object)) { return none }
	} else if object.exotic_slots.proxy_object != none || !callable_copies_arguments(target) {
		return none
	}
	start := frame.arguments_offset() + 1
	if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.forwarded_call_slices++ } }
	return unsafe { borrow_argument_values(&frame.values[start], count - 1) }
}
