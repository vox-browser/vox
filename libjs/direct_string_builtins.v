module libjs

import math
import os

// String.prototype.charCodeAt(index) on a primitive string and
// String.fromCharCode(code) with an int32 operand, called with one argument:
// their conversions are identities for these operands, so
// NativeFunction.call_in_frame() computes the result without entering a
// native call frame, for interpreted and compiled callers alike.
// Proof-of-work and payload decoding loops (ChatGPT's sentinel) call them
// per character.
// VOX_LIBJS_DIRECT_STRING_BUILTINS=0 calls the native functions as before.
const direct_string_builtins = os.getenv('VOX_LIBJS_DIRECT_STRING_BUILTINS') != '0'

// Keep this experiment opt-in. Both GitHub replay cohorts had slower
// median launch-to-PNG times with direct includes.
const direct_string_includes = os.getenv('VOX_LIBJS_DIRECT_STRING_INCLUDES') == '1'

$if test {
	__global direct_string_builtin_calls_for_test u64
}

@[inline]
fn (mut vm VM) direct_string_builtin_call(callable &NativeFunction, this_value Value, argument &Value) ?Value {
	if !direct_string_builtins || argument == unsafe { nil } { return none }
	value := unsafe { *argument }
	behaviour := voidptr(callable.behaviour)
	// With two primitive strings there is no observable IsRegExp or
	// ToString work. The omitted position converts to zero.
	if direct_string_includes && behaviour == voidptr(string_prototype_includes) {
		if !this_value.is_string() || !value.is_string() || vm.did_reach_stack_space_limit() {
			return none
		}
		stack := vm.interpreter_stack()
		if stack.top_ + frame_size_in_bytes(1) > stack.limit { return none }
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.direct_string_includes_calls++ }
		}
		$if test { direct_string_builtin_calls_for_test++ }
		return Value.from_bool(string_index_of(this_value.as_string().utf16, value.as_string().utf16, 0) != none)
	}
	if !value.is_int32() { return none }
	if behaviour == voidptr(string_prototype_char_code_at) {
		if !this_value.is_string() { return none }
		text := unsafe { &PrimitiveString(this_value.bits) }
		index := int(value.as_i32())
		$if test { direct_string_builtin_calls_for_test++ }
		if index < 0 || index >= text.length_in_utf16_code_units() {
			return Value.from_f64(math.nan())
		}
		return Value.from_i32(int(text.utf16.as_slice()[index]))
	}
	if behaviour == voidptr(string_constructor_from_char_code) {
		$if test { direct_string_builtin_calls_for_test++ }
		return Value.from_string(vm.create_single_code_unit_string(u16(value.as_i32())))
	}
	return none
}
