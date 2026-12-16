module libjs

import math
import os

const materialize_literal_matches = os.getenv('VOX_LIBJS_MATERIALIZE_LITERAL_MATCHES') == '1'
const trace_literal_matches = os.getenv('VOX_LIBJS_TRACE_LITERAL_MATCHES') == '1'

const local_replace_slots = os.getenv('VOX_LIBJS_BORROW_REPLACE_SLOTS') != '0'
const trace_local_replace_slots = os.getenv('VOX_LIBJS_BORROW_REPLACE_SLOTS_TRACE') == '1'

const pooled_replace_exec = os.getenv('VOX_LIBJS_POOLED_REPLACE_EXEC') == '1'

$if test {
	__global internal_regexp_replace_results_disabled bool
	pub fn set_internal_regexp_replace_results_for_testing(enabled bool) {
		internal_regexp_replace_results_disabled = !enabled
	}
}

// RegExpExec's intrinsic result is not exposed by @@replace. Keep its captures
// in an internal record instead of constructing an ordinary JavaScript array
// which is immediately read back. Custom exec results retain every Get/coercion.
struct RegExpReplaceResult {
	matched bool
	object ?&Object
	values []Value
	position uint
	span_end i32 = -1
	capture_count uint
	groups Value = js_undefined()
}

struct RegExpReplaceParts {
	matched &PrimitiveString
	position uint
	captures []Value
	named Value
}

// A fixed-array slice copies the buffer. Borrow it only for synchronous
// matching and capture conversion, neither operation retains the array.
@[unsafe]
fn borrow_replace_bounds(data &i32, count int) []i32 {
	return array{data: unsafe { data }, len: count, cap: count, element_size: int(sizeof(i32)), flags: .nofree}
}

fn (mut regex RegExpObject) builtin_replace_result(mut vm VM, text &PrimitiveString, literal bool) !RegExpReplaceResult {
	// Only strings and offsets survive this call. Give each invocation its
	// own bounds, including reentrant exec from lastIndex conversion.
	count := int(regex.compiled().program.capture_count + 1) * 2
	if local_replace_slots && count <= 8 {
		mut storage := [8]i32{init: -1}
		mut bounds := unsafe { borrow_replace_bounds(&i32(storage), count) }
		if trace_local_replace_slots { eprintln('VOX_LOCAL_REPLACE_SLOTS count=${count}') }
		if !regex.match_into_slots(mut vm, text, mut bounds)! { return RegExpReplaceResult{} }
		return regex.replace_result_from_slots(mut vm, text, bounds, literal)
	}
	slots := regex.builtin_exec_slots(mut vm, text)!
	if slots.len == 0 { return RegExpReplaceResult{} }
	return regex.replace_result_from_slots(mut vm, text, slots, literal)
}

fn (regex &RegExpObject) replace_result_from_slots(mut vm VM, text &PrimitiveString, slots []i32, literal bool) !RegExpReplaceResult {
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.regexp_replace_results++ }
	}
	// Literal templates never inspect private captures. Retain only offsets
	// and the count needed to charge the same budget after all exec calls.
	if literal && regex.compiled().program.named_groups.len == 0 {
		if trace_literal_matches { eprintln('VOX_LITERAL_MATCH slots=${slots.len}') }
		return RegExpReplaceResult{
			matched: true
			position: uint(slots[0])
			span_end: slots[1]
			capture_count: uint(slots.len / 2 - 1)
		}
	}
	mut values := []Value{cap: slots.len / 2}
	for index := 0; index < slots.len; index += 2 {
		values << if pair := regex_capture_pair(slots,uint(index/2)) {
			Value.from_string(vm.adopt_string(utf16_string_from_code_units(text.utf16.as_slice()[int(pair.start)..int(pair.end)])))
		} else { js_undefined() }
	}
	mut groups := js_undefined()
	if regex.compiled().program.named_groups.len > 0 {
		mut named := Object.create(vm.realm(), none)
		for group in regex.compiled().program.named_groups {
			key := PropertyName.from_str(group.name)
			if !named.has_own_property(key) || named.get(mut vm, key)!.is_undefined() {
				named.create_data_property_or_throw(mut vm, key, values[int(group.index)])!
			}
		}
		groups = Value.from_object(named)
	}
	return RegExpReplaceResult{matched: true, values: values, position: uint(slots[0]), groups: groups}
}

fn ordinary_replace_result(result Value) RegExpReplaceResult {
	return if result.is_null() { RegExpReplaceResult{} } else {
		RegExpReplaceResult{matched: true, object: result.as_object()}
	}
}

// This is the same native call boundary as NativeFunction.call_in_frame, with
// a typed internal return. In particular, budget failures and incompatible
// receivers see the original exec function, realm, arguments and stack frame.
fn (mut function NativeFunction) call_replace_exec_in_frame(mut vm VM, object &Object, text &PrimitiveString, literal bool) !RegExpReplaceResult {
	if use_native_frame_slots() && !pooled_replace_exec {
		mut stack := vm.interpreter_stack()
		mark := stack.top()
		mut callee := stack.allocate_native_frame(1) or {
			return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
		}
		defer { stack.release_native_frame(mut callee, mark) }
		// enter_call_frame copies the single argument before exec can reenter JS.
		arguments := [Value.from_string(text)]!
		function.enter_call_frame(mut vm, mut callee, Value.from_object(object), arguments[..])!
		defer { vm.pop_current_context() }
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.regexp_replace_native_frames++ }
		}
		mut regex := regexp_receiver(mut vm)!
		return regex.builtin_replace_result(mut vm, text, literal)
	}
	caller := vm.current_context()
	mut stack := vm.interpreter_stack()
	mark := stack.top()
	mut callee := stack.allocate_reusable(0, []Value{}, 1) or {
		return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
	}
	defer { stack.deallocate(mark) }
	callee.copy_call_arguments([Value.from_string(text)])
	callee.passed_argument_count = 1
	callee.function = FunctionObject(&function)
	callee.realm = function.realm_
	callee.this_value = Value.from_object(object)
	callee.call_environment = caller.call_environment
	callee.lexical_environment = caller.lexical_environment
	callee.variable_environment = caller.variable_environment
	callee.private_environment = caller.private_environment
	vm.push_execution_context_checked(mut callee)!
	defer { vm.pop_current_context() }
	mut regex := regexp_receiver(mut vm)!
	return regex.builtin_replace_result(mut vm, text, literal)
}

fn regexp_exec_for_replace(mut vm VM, object &Object, text &PrimitiveString, literal bool) !RegExpReplaceResult {
	$if test {
		if internal_regexp_replace_results_disabled || builtin_profile_enabled {
			return ordinary_replace_result(regexp_exec(mut vm, object, text)!)
		}
	}
	exec := object.get(mut vm, regexp_exec_key)!
	if exec.is_function() {
		mut function := exec.as_function()
		if mut function is NativeFunction {
			if function.intrinsic_regexp_exec {
				return function.call_replace_exec_in_frame(mut vm, object, text, literal)
			}
		}
		result := call(mut vm, exec, Value.from_object(object), [Value.from_string(text)])!
		if !result.is_object() && !result.is_null() {
			return vm.throw_error(.type_error, 'RegExp exec must return an object or null')
		}
		return ordinary_replace_result(result)
	}
	mut regex := object.regexp_object() or { return vm.throw_error(.type_error, 'RegExp exec requires RegExp internal slots') }
	return regex.builtin_replace_result(mut vm, text, literal)
}

fn (result RegExpReplaceResult) match_text(mut vm VM) !&PrimitiveString {
	if object := result.object {
		return object.get(mut vm, PropertyName.from_number(0))!.to_primitive_string(mut vm)
	}
	return result.values[0].as_string()
}

fn (result RegExpReplaceResult) parts(mut vm VM, input_length uint) !RegExpReplaceParts {
	if object := result.object {
		length := length_of_array_like(mut vm, object)!
		count := if length == 0 { u64(0) } else { length - 1 }
		matched := object.get(mut vm, PropertyName.from_number(0))!.to_primitive_string(mut vm)!
		position := uint(math.min(math.max(object.get(mut vm, PropertyName.from_str('index'))!.to_integer_or_infinity(mut vm)!, 0), f64(input_length)))
		mut captures := []Value{}
		for index := u64(1); index <= count; index++ {
			vm.consume_execution_budget()!
			capture := object.get(mut vm, PropertyName.from_str(index.str()))!
			captures << if capture.is_undefined() { capture } else { Value.from_string(capture.to_primitive_string(mut vm)!) }
		}
		return RegExpReplaceParts{matched, position, captures, object.get(mut vm, PropertyName.from_str('groups'))!}
	}
	mut captures := []Value{cap: result.values.len - 1}
	for index in 1 .. result.values.len {
		vm.consume_execution_budget()!
		captures << result.values[index]
	}
	return RegExpReplaceParts{result.values[0].as_string(), result.position, captures, result.groups}
}
