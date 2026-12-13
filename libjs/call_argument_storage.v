module libjs

$if test {
	__global borrowed_call_arguments_disabled bool
	__global borrowed_call_arguments_diagnostic bool
	__global borrowed_call_arguments_count u64
	pub fn set_borrowed_call_arguments_for_testing(enabled bool) { borrowed_call_arguments_disabled = !enabled }
	pub fn diagnose_borrowed_call_arguments_for_testing(enabled bool) u64 {
		previous := borrowed_call_arguments_count
		borrowed_call_arguments_count = 0
		borrowed_call_arguments_diagnostic = enabled
		return previous
	}
}

fn can_borrow_call_arguments(value Value) bool {
	return borrowing_call_target(value) != none
}

// Resolve the target before borrowing argument storage. The caller can use
// this same function record when reading the arguments has no author hooks.
fn borrowing_call_target(value Value) ?FunctionObject {
	if !value.is_object() { return none }
	object := unsafe { &Object(value.bits) }
	if object.exotic_slots.proxy_object != none { return none }
	callable := object.callable() or { return none }
	return if callable_copies_arguments(callable) { ?FunctionObject(callable) } else { none }
}

// Only these callees copy into their own frames before running author code.
@[inline]
fn callable_copies_arguments(callable FunctionObject) bool {
	$if test { if borrowed_call_arguments_disabled { return false } }
	eligible := if callable is NativeFunction { true }
		else if callable is ECMAScriptFunction { callable.data.kind == .normal }
		else { false }
	$if test { if eligible && borrowed_call_arguments_diagnostic { borrowed_call_arguments_count++ } }
	return eligible
}

// The caller owns and bounds the stack storage for the entire synchronous call.
// Only callees that copy the slice may receive it; no append/free is permitted.
@[unsafe]
fn borrow_argument_values(data &Value, count int) []Value {
	return array{ data: unsafe { data }, len: count, cap: count, element_size: int(sizeof(Value)) }
}
