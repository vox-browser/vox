module libjs

import os

// The generated library supplies only instruction/layout integers. Runtime
// values and callbacks always come from the current invocation, never disk.
const native_property_plan_words = 11
const check_native_property_plans = os.getenv('VOX_LIBJS_NATIVE_CHECK_PROPERTY_PLANS') == '1'
const native_shaped_string_reads = os.getenv('VOX_LIBJS_NATIVE_SHAPED_STRING_READS') != '0'
const native_shaped_inherited_reads = os.getenv('VOX_LIBJS_NATIVE_SHAPED_INHERITED_READS') != '0'
const native_direct_property_operands = os.getenv('VOX_LIBJS_NATIVE_DIRECT_PROPERTY_OPERANDS') != '0'
const shaped_hint_accessor_metadata = os.getenv('VOX_LIBJS_SHAPED_HINT_ACCESSOR_METADATA') == '1'

$if test {
	__global native_property_reads_disabled bool
	pub fn set_native_property_reads_for_testing(enabled bool) { native_property_reads_disabled = !enabled }
}

fn use_native_property_reads() bool {
	$if test { if native_property_reads_disabled { return false } }
	return true
}

@[inline]
fn native_property_callback(compiler_owned bool) voidptr {
	if compiler_owned && !check_native_property_plans && !checked_interpreter_operands
		&& use_native_property_reads() && use_native_dynamic_dispatch() {
		return voidptr(native_owned_property_step)
	}
	return voidptr(native_property_step)
}

fn native_property_helpers() string {
	sample := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	offset := uint(&sample.property_read_step) - uint(&sample)
	return '#include <string.h>
typedef uint32_t (*PropertyRead)(void*,void*);
_Static_assert(sizeof(PropertyRead)==${sizeof(voidptr)}, "Property callback size");
static PropertyRead property_reader(void *state) {
 PropertyRead fn; memcpy(&fn,(char*)state+${offset},sizeof(fn)); return fn;
}'
}

fn native_property_words(instruction Instruction, executable &Executable, pc u32) ?[native_property_plan_words]u32 {
	if !use_native_property_reads() || instruction.op != .get_property { return none }
	lhs := instruction.lhs.slot(executable, 0, false) or { return none }
	rhs := instruction.rhs.slot(executable, 0, false) or { return none }
	dst := instruction.dst.slot(executable, 0, true) or { return none }
	return [pc, lhs, rhs, dst, instruction.lhs.raw, instruction.rhs.raw, instruction.dst.raw,
		executable.registers_and_locals_count, u32(executable.constants.len),
		executable.local_index_base, u32(executable.local_variable_names.len)]!
}

fn native_property_plan_text(plan [native_property_plan_words]u32) string {
	return '${plan[0]},${plan[1]},${plan[2]},${plan[3]},${plan[4]},${plan[5]},${plan[6]},${plan[7]},${plan[8]},${plan[9]},${plan[10]}'
}

fn native_property_plan(instruction Instruction, executable &Executable, pc u32) ?string {
	plan := native_property_words(instruction, executable, pc) or { return none }
	return native_property_plan_text(plan)
}

@[inline]
fn native_property_layout_matches(executable &Executable, plan &u32) bool {
	return unsafe { executable.registers_and_locals_count == plan[7]
		&& u32(executable.constants.len) == plan[8]
		&& executable.local_index_base == plan[9]
		&& u32(executable.local_variable_names.len) == plan[10] }
}

fn native_property_step(opaque voidptr, opaque_plan voidptr) u32 {
	mut invocation := unsafe { &NativeInvocation(opaque) }
	plan := unsafe { &u32(opaque_plan) }
	pc := unsafe { plan[0] }
	executable := invocation.executable
	if pc >= u32(executable.instructions.len) {
		invocation.failure = error('Native property instruction out of range')
		return 0xffffffff
	}
	instruction := &executable.instructions[pc]
	if !use_native_property_reads() || !use_native_dynamic_dispatch()
		|| instruction.op != .get_property || !native_property_layout_matches(executable, plan)
		|| instruction.lhs.raw != unsafe { plan[4] }
		|| instruction.rhs.raw != unsafe { plan[5] }
		|| instruction.dst.raw != unsafe { plan[6] } {
		return native_slow_step(opaque, pc)
	}
	return native_property_step_at(mut invocation, plan, instruction.strict, false)
}

// The selected entry and plan describe the immutable executable that was
// validated before this invocation. Values, frame storage and object
// behavior still come from the live VM.
fn native_owned_property_step(opaque voidptr, opaque_plan voidptr) u32 {
	mut invocation := unsafe { &NativeInvocation(opaque) }
	plan := unsafe { &u32(opaque_plan) }
	strict := unsafe { (&Instruction(invocation.executable.instructions.data) + plan[0]).strict }
	return native_property_step_at(mut invocation, plan, strict, true)
}

@[inline]
fn native_property_step_at(mut invocation NativeInvocation, plan &u32, strict bool, compiler_owned bool) u32 {
	pc := unsafe { plan[0] }
	mut vm := invocation.vm
	mut frame := vm.current_context()
	frame.program_counter = pc
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.slow_steps++ }
	}
	vm.consume_execution_budget() or {
		invocation.failure = err
		return 0xffffffff
	}
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.direct_slow_steps++
			tier.activity.specialized_property_steps++
		}
	}
	vm.execute_planned_property(invocation.executable, plan, strict, compiler_owned) or {
		if is_throw_completion(err) && vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
			return frame.program_counter
		}
		invocation.failure = err
		return 0xffffffff
	}
	frame.program_counter = pc + 1
	return pc + 1
}

// A shaped ordinary object's own key and value share a packed offset.
// Check the live string or canonical index before constructing a PropertyName.
// Accessors, lazy prototypes and every ambiguous case use ordinary [[Get]].
@[inline]
fn (object &Object) shaped_string_hint_value(text &PrimitiveString, position u32) Value {
	shape := object.property_shape
	if shape == unsafe { nil } || position >= u32(object.properties.len) || shape.dense_array
		|| position >= u32(shape.metadata.len) || object.array_object != none
		|| voidptr(object.exotic_slots) != voidptr(empty_exotic_object_slots)
		|| !use_wide_property_hints() || !use_direct_property_reads() {
		return js_special_empty_value()
	}
	property := unsafe { &PropertyMetadata(shape.metadata.data) + position }
	// Replacing a data property with an accessor updates the shape at this offset.
	if shaped_hint_accessor_metadata && property.attributes & shape_accessor != 0 {
		return js_special_empty_value()
	}
	if !shaped_string_key_matches(property.key, text) { return js_special_empty_value() }
	value := unsafe { (&Value(object.properties.data))[position] }
	if (!shaped_hint_accessor_metadata && value.is_accessor())
		|| u64(value.bits) == lazy_function_prototype_bits {
		return js_special_empty_value()
	}
	return value
}

@[inline]
fn shaped_string_key_matches(key PropertyName, text &PrimitiveString) bool {
	if key.kind == .number_key {
		index := property_name_array_index(&text.utf16)
		return index != 0xffffffff && index == key.number
	}
	return key.kind == .string_key && key.string_value != unsafe { nil }
		&& key.string_value.count == text.utf16.count
		&& utf16_spans_equal(key.string_value.units, text.utf16.units, text.utf16.count)
}

// An inherited hint identifies an offset, while the live shape and prototype
// still establish absence on the receiver and identity on the holder.
@[inline]
fn (object &Object) shaped_inherited_string_hint_value(text &PrimitiveString, position u32) Value {
	// Flipping the high bit also puts own-property offsets out of range.
	held := position ^ inherited_property_hint
	if held >= shape_property_limit {
		return js_special_empty_value()
	}
	// Index-like text may normalize to a numeric key, which the filter
	// does not describe.
	if text.utf16.count > 0 && u32(unsafe { text.utf16.units[0] }) - u32(`0`) <= 9 {
		return js_special_empty_value()
	}
	shape := object.property_shape
	if shape == unsafe { nil } || shape.dense_array {
		return js_special_empty_value()
	}
	if shape.metadata.len != 0 && (!filter_shaped_string_lookups
		|| shape.string_key_filter & shaped_string_key_bit(&text.utf16) != 0) {
		return js_special_empty_value()
	}
	if object.array_object != none || voidptr(object.exotic_slots) != voidptr(empty_exotic_object_slots) {
		return js_special_empty_value()
	}
	parent := object.prototype or { return js_special_empty_value() }
	return parent.shaped_string_hint_value(text, held)
}

fn (mut vm VM) execute_planned_property(executable &Executable, plan &u32, strict bool, compiler_owned bool) ! {
	mut frame := vm.current_context()
	lhs := unsafe { plan[1] }
	rhs := unsafe { plan[2] }
	direct_frame := compiler_owned && native_direct_property_operands
	length := u64(frame.values.len)
	mut left := Value{}
	mut right := Value{}
	if direct_frame && u64(lhs) < length && u64(rhs) < length {
		values := unsafe { &Value(frame.values.data) }
		left = unsafe { values[lhs] }
		right = unsafe { values[rhs] }
	} else {
		left = frame.checked_dispatch_value(lhs)!
		if left.is_special_empty_value() {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
		}
		right = frame.checked_dispatch_value(rhs)!
	}
	if left.is_special_empty_value() || right.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	mut result := js_undefined()
	if left.is_object() && right.is_string() && use_compact_reference_reads() && use_primitive_property_keys() {
		// A string key needs no coercion. Keep the ordinary object machinery
		// (including proxies and host getters) without packaging a ToPropertyKey
		// result or redispatching the primitive/nullish cases.
		$if test { if primitive_property_keys_diagnostic { primitive_property_keys_strings++ } }
		vm.record_compact_reference_read()
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.specialized_object_property_steps++ }
		}
		// Keep the position on the executable so compiled reads and interpreter
		// reads reuse it and still check the live key and receiver shape.
		hint := executable.property_hint(unsafe { plan[0] })
		// The string and object tags above are sufficient for the borrowed
		// cells. The checked path keeps the public Value conversions.
		object := if direct_frame { unsafe { &Object(left.bits) } } else { left.as_object() }
		text := if direct_frame { unsafe { &PrimitiveString(right.bits) } } else { right.as_string() }
		if compiler_owned && native_shaped_string_reads {
			position := unsafe { *hint }
			direct := object.shaped_string_hint_value(text, position)
			if !direct.is_special_empty_value() {
				$if test { if property_hint_diagnostics { property_hint_hits++ } }
				record_direct_property_read()
				if mut tier := vm.native_tier {
					if tier.diagnostics {
						tier.activity.native_shaped_string_steps++
						if direct_frame { tier.activity.native_direct_shaped_steps++ }
					}
				}
				return frame.store_dispatch_value(unsafe { plan[3] }, direct)
			}
			if native_shaped_inherited_reads {
				inherited := object.shaped_inherited_string_hint_value(text, position)
				if !inherited.is_special_empty_value() {
					$if test { if property_hint_diagnostics { inherited_property_hint_hits++ } }
					record_direct_property_read()
					if mut tier := vm.native_tier {
						if tier.diagnostics { tier.activity.native_shaped_inherited_hits++ }
					}
					return frame.store_dispatch_value(unsafe { plan[3] }, inherited)
				}
			}
		}
		result = object.hinted_get(mut vm, PropertyName.from_primitive_string(text), left, hint)!
	} else if left.is_string() && right.is_string() && use_compact_reference_reads()
		&& use_primitive_property_keys() {
		// Both tags were checked above.
		text := unsafe { &PrimitiveString(left.bits) }
		name := unsafe { &PrimitiveString(right.bits) }
		if direct_virtual_length_reads && matches_builtin_length(&name.utf16) {
			result = Value.from_f64(f64(text.utf16.count))
		} else {
			direct := vm.string_prototype_method_read(name, executable.property_hint(unsafe { plan[0] }))
			result = if direct.is_special_empty_value() { vm.execute_property_read(left, right, strict)! } else { direct }
		}
	} else {
		result = vm.execute_property_read(left, right, strict)!
	}
	mut dst := unsafe { plan[3] }
	if !compiler_owned {
		// A getter or coercion can call an embedder that allows bytecode edits.
		// Resolve a changed destination before writing to the live frame.
		instruction := &executable.instructions[unsafe { plan[0] }]
		if instruction.dst.raw != unsafe { plan[6] } || !native_property_layout_matches(executable, plan) {
			dst = instruction.dst.slot(executable, frame.argument_count, true)!
		}
	}
	frame.store_dispatch_value(dst, result)!
}
