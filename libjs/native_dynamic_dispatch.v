module libjs

import os

const interpreted_shaped_string_reads = os.getenv('VOX_LIBJS_INTERPRETED_SHAPED_STRING_READS') != '0'
// Method reads on primitive strings (s.charCodeAt) take String.prototype's
// data property at the site's hinted slot; =0 looks it up each time.
const shaped_string_prototype_reads = os.getenv('VOX_LIBJS_SHAPED_STRING_PROTOTYPE_READS') != '0'
const compact_call_dispatch = os.getenv('VOX_LIBJS_COMPACT_CALL_DISPATCH') != '0'
const direct_short_call_targets = os.getenv('VOX_LIBJS_DIRECT_SHORT_CALL_TARGETS') != '0'
const direct_native_property_write_dispatch = os.getenv('VOX_LIBJS_DIRECT_NATIVE_PROPERTY_WRITES') != '0'
	&& !checked_interpreter_operands

$if test {
	__global shaped_string_prototype_reads_for_test u64
	__global fast_binding_reads_disabled bool
	pub fn set_fast_binding_reads_for_testing(enabled bool) { fast_binding_reads_disabled = !enabled }
	__global native_dynamic_dispatch_disabled bool
	__global compact_reference_reads_disabled bool
	pub fn set_compact_reference_reads_for_testing(enabled bool) { compact_reference_reads_disabled = !enabled }
	pub fn set_native_dynamic_dispatch_for_testing(enabled bool) { native_dynamic_dispatch_disabled = !enabled }
}
fn use_native_dynamic_dispatch() bool {
	$if test { if native_dynamic_dispatch_disabled { return false } }
	return true
}

fn use_compact_reference_reads() bool {
	$if test { if compact_reference_reads_disabled { return false } }
	return true
}
fn (mut vm VM) record_compact_reference_read() {
	if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.compact_reference_reads++ } }
}

fn use_fast_binding_reads() bool {
	$if test { if fast_binding_reads_disabled { return false } }
	return true
}

fn (mut vm VM) own_global_data_binding(environment Environment, name Utf16String) ?Value {
	if environment is GlobalEnvironment {
		if environment.object_record.with_environment { return none }
		if environment.declarative_record.bindings.len != 0 && environment.declarative_record.has_binding_named(name) { return none }
		object := environment.object_record.binding_object
		if object.exotic_slots.proxy_object != none || object.exotic_object_slots().host_properties != none || object.exotic_object_slots().typed_array != none
			|| object.exotic_slots.string_object != none || object.exotic_slots.arguments_object != none
			|| object.exotic_object_slots().legacy_platform_object != none || object.array_object != none { return none }
		value := vm.live_global_data_binding(object, name) or { return none }
		if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.own_global_binding_reads++ } }
		return value
	}
	return none
}

// Shared with the interpreter: native dynamic operations retain the same
// conversions, argument ownership and error paths without entering its large
// all-opcode switch. Budget and exception dispatch stay in native_slow_step.
@[inline]
fn (mut vm VM) execute_call_instruction(instruction &Instruction, executable &Executable, left Value, right Value) !Value {
	return vm.execute_call_instruction_with_argument_slot(instruction, executable, left, right, 0, 0)
}

@[inline]
fn (mut vm VM) execute_call_instruction_with_argument_slot(instruction &Instruction, executable &Executable, left Value, right Value, argument_start_plus_one u32, argument_pair u32) !Value {
	if compact_call_dispatch && instruction.arguments.len <= 1 && instruction.op == .call {
		return vm.dispatch_short_call(instruction, executable, left, right, argument_start_plus_one)
	}
	return vm.dispatch_general_call(instruction, executable, left, right,
		argument_start_plus_one, argument_pair)
}

fn (mut vm VM) dispatch_short_call(instruction &Instruction, executable &Executable, left Value, right Value, argument_start_plus_one u32) !Value {
	if direct_short_call_targets && use_call_argument_workspaces() {
		$if test {
			if borrowed_call_arguments_disabled || borrowed_call_arguments_diagnostic {
				return vm.dispatch_borrowable_short_call(instruction, executable, left, right,
					argument_start_plus_one)
			}
		}
		if left.is_object() {
			object := unsafe { &Object(left.bits) }
			if object.exotic_slots.proxy_object == none {
				if mut callable := object.callable() {
					count := int(instruction.arguments.len)
					mut argument := unsafe { &Value(nil) }
					if count != 0 {
						if !single_call_argument_slot_enabled || checked_interpreter_operands {
							return vm.dispatch_borrowable_short_call(instruction, executable, left, right,
								argument_start_plus_one)
						}
						frame := vm.current_context()
						if frame.exposed {
							return vm.dispatch_borrowable_short_call(instruction, executable, left, right,
								argument_start_plus_one)
						}
						argument = frame.single_call_argument(instruction, executable, argument_start_plus_one)
						if argument.is_special_empty_value() {
							return vm.throw_error(.internal_error, 'Bytecode read an uninitialized argument')
						}
					}
					// Use the checked type while the caller's slots are still live.
					// Each concrete body copies them before it can run author code.
					if mut callable is ECMAScriptFunction {
						if callable.data.kind == .normal {
							vm.record_concrete_short_call(count)
							return callable.call_ordinary_body(mut vm, right, unsafe { borrow_argument_values(argument, count) })
						}
					} else if mut callable is NativeFunction {
						vm.record_concrete_short_call(count)
						return callable.call_in_frame(mut vm, right, unsafe { borrow_argument_values(argument, count) }, unsafe { nil })
					}
				}
			}
		}
		return vm.dispatch_call_with_copied_arguments(instruction, executable, left, right, none)
	}
	return vm.dispatch_borrowable_short_call(instruction, executable, left, right, argument_start_plus_one)
}

@[inline]
fn (mut vm VM) record_concrete_short_call(count int) {
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.direct_short_call_targets++
			tier.activity.single_call_arguments_borrowed += u64(count)
		}
	}
}

fn (mut vm VM) dispatch_borrowable_short_call(instruction &Instruction, executable &Executable,
	left Value, right Value, argument_start_plus_one u32) !Value {
	resolved := borrowing_call_target(left)
	if use_call_argument_workspaces() {
		if target := resolved {
			if instruction.arguments.len == 0 {
				return call_resolved_function(mut vm, target, right, unsafe { borrow_argument_values(nil, 0) })
			}
			if single_call_argument_slot_enabled && !checked_interpreter_operands {
				frame := vm.current_context()
				if !frame.exposed {
					return vm.execute_borrowed_single_argument(frame, instruction, executable, target,
						right, argument_start_plus_one)
				}
			}
			return vm.execute_reused_argument_call(instruction, executable, target, right, argument_start_plus_one, 0)
		}
	}
	return vm.dispatch_call_with_copied_arguments(instruction, executable, left, right, resolved)
}

fn (mut vm VM) dispatch_general_call(instruction &Instruction, executable &Executable, left Value, right Value, argument_start_plus_one u32, argument_pair u32) !Value {
	resolved := if instruction.op == .call && instruction.arguments.len <= call_argument_workspace_capacity {
		borrowing_call_target(left)
	} else { none }
	if use_call_argument_workspaces() {
		if target := resolved {
			return vm.execute_reused_argument_call(instruction, executable, target, right, argument_start_plus_one, argument_pair)
		}
	}
	return vm.copy_and_dispatch_call(instruction, executable, left, right, resolved)
}

// Keep the local array and the owning-list path out of the common dispatch
// frame. Constructors, exposed argument storage and custom targets retain
// the original argument preparation and error ordering.
@[noinline]
fn (mut vm VM) dispatch_call_with_copied_arguments(instruction &Instruction, executable &Executable, left Value, right Value, resolved ?FunctionObject) !Value {
	return vm.copy_and_dispatch_call(instruction, executable, left, right, resolved)
}

@[inline]
fn (mut vm VM) copy_and_dispatch_call(instruction &Instruction, executable &Executable, left Value, right Value, resolved ?FunctionObject) !Value {
	frame := vm.current_context()
	// These concrete callees copy their arguments into owned frames before
	// executing user code. Custom callables and constructors may retain
	// their input slice and therefore keep the owning allocation path.
	mut local_arguments := [call_argument_workspace_capacity]Value{}
	borrow := resolved != none
	mut call_arguments := if borrow { unsafe { borrow_argument_values(&local_arguments[0], int(instruction.arguments.len)) } }
		else { []Value{len: int(instruction.arguments.len)} }
	if instruction.op == .super_construct && instruction.strict {
		call_arguments = []Value{cap: int(frame.passed_argument_count) + int(instruction.arguments.len)}
	}
	if instruction.op == .super_construct && instruction.strict {
		for index in 0 .. frame.passed_argument_count { call_arguments << frame.argument(index) }
	}
	for argument_index, operand in executable.arguments_of(instruction.arguments) {
		argument := if checked_interpreter_operands {
			frame.checked_dispatch_value(operand.slot(executable, frame.argument_count, false)!)!
		} else {
			// run_executable() validated this executable for the frame.
			unsafe { (&Value(frame.values.data))[operand.validated_slot(executable)] }
		}
		if argument.is_special_empty_value() {
			return vm.throw_error(.internal_error,
				'Bytecode read an uninitialized argument')
		}
		if instruction.op == .super_construct && instruction.strict { call_arguments << argument }
		else { call_arguments[argument_index] = argument }
	}
	if instruction.op == .super_construct {
		return construct_super(mut vm, left, call_arguments)
	} else if instruction.op == .construct {
		// Interpreter/SlowPaths.cpp::execute_asm_call, Construct branch.
		object := construct(mut vm, left, call_arguments, none)!
		return Value.from_object(object)
	} else if target := resolved {
		return call_resolved_function(mut vm, target, right, call_arguments)
	} else {
		return call(mut vm, left, right, call_arguments)
	}
}

fn (mut vm VM) execute_property_read(left Value, right Value, strict bool) !Value {
	// Nullish bases fail before invoking the key's coercion hooks.
	if left.is_nullish() {
		name := if right.is_string() { right.as_string().str() } else { right.str() }
		return vm.throw_error_type(.type_error, .to_object_null_or_undefined_with_property,
			name, left.str())
	}
	key := right.to_property_key(mut vm)!
	if left.is_string() {
		if own := left.as_string().get_own_property(mut vm, key) { return own }
	}
	if left.is_object() && use_compact_reference_reads() {
		vm.record_compact_reference_read()
		return left.as_object().internal_get(mut vm, key, left)
	}
	return Reference.for_value(left, key, none, strict).get_value(mut vm)
}

@[inline]
fn record_interpreted_property_string_key(key_operand Operand) {
	$if test {
		if key_operand.raw >> 29 == u32(OperandType.constant) { constant_key_hits++ }
		else if primitive_property_keys_diagnostic { primitive_property_keys_strings++ }
	}
}

// These reads only touch live shape metadata and data slots. They cannot call
// a getter, coerce a key, or change the frame's value storage.
@[inline]
fn (mut vm VM) interpreted_shaped_read(object &Object, text &PrimitiveString, position u32, in_loop bool) Value {
	inherited := position & inherited_property_hint != 0
	value := if inherited {
		// With own properties, checking the string filter before delegating
		// can repeat receiver lookup work on a collision.
		if !in_loop || object.properties.len != 0 { return js_special_empty_value() }
		object.shaped_inherited_string_hint_value(text, position)
	} else {
		object.shaped_string_hint_value(text, position)
	}
	if value.is_special_empty_value() { return value }
	$if test {
		if property_hint_diagnostics {
			if inherited { inherited_property_hint_hits++ }
			else { property_hint_hits++ }
		}
	}
	record_direct_property_read()
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.compact_reference_reads++
			if inherited { tier.activity.interpreted_shaped_inherited_hits++ }
			else { tier.activity.interpreted_shaped_string_hits++ }
			if in_loop { tier.activity.inline_interpreted_shaped_hits++ }
		}
	}
	return value
}

// execute_property_read() for a get_property instruction with its position hint.
// A loop that checked a shaped hint already classified both operands.
fn (mut vm VM) execute_property_read_at(left Value, right Value, key_operand Operand, strict bool, hint &u32, shaped_hint_checked bool) !Value {
	if shaped_hint_checked || (left.is_object() && use_compact_reference_reads()) {
		object := unsafe { &Object(left.bits) }
		key := if shaped_hint_checked || (interpreted_shaped_string_reads && !convert_constant_keys
			&& use_primitive_property_keys() && right.is_string()) {
			text := unsafe { &PrimitiveString(right.bits) }
			record_interpreted_property_string_key(key_operand)
			if !shaped_hint_checked {
				value := vm.interpreted_shaped_read(object, text, unsafe { *hint }, false)
				if !value.is_special_empty_value() { return value }
			}
			if direct_virtual_length_reads && use_direct_property_reads() {
				if array := object.array_object {
					if voidptr(object.exotic_slots) == voidptr(empty_exotic_object_slots)
						&& matches_builtin_length(&text.utf16) {
						vm.record_direct_virtual_length(true)
						return Value.from_f64(f64(array.length))
					}
				}
			}
			PropertyName.from_primitive_string(text)
		} else {
			vm.operand_property_key(key_operand, right)!
		}
		vm.record_compact_reference_read()
		return object.hinted_get(mut vm, key, left, hint)
	}
	// A primitive string's own properties are its length and indices; any
	// other key is String.prototype.[[Get]] with the string as receiver, as
	// GetValue on ToObject(string) does.
	if left.is_string() && use_compact_reference_reads() {
		text := unsafe { &PrimitiveString(left.bits) }
		if direct_virtual_length_reads && !convert_constant_keys && use_primitive_property_keys()
			&& right.is_string() {
			name := unsafe { &PrimitiveString(right.bits) }
			if matches_builtin_length(&name.utf16) {
				$if test {
					if key_operand.raw >> 29 == u32(OperandType.constant) { constant_key_hits++ }
					else if primitive_property_keys_diagnostic { primitive_property_keys_strings++ }
				}
				vm.record_direct_virtual_length(false)
				return Value.from_f64(f64(text.utf16.count))
			}
			value := vm.string_prototype_method_read(name, hint)
			if !value.is_special_empty_value() { return value }
		}
		key := vm.operand_property_key(key_operand, right)!
		if own := text.get_own_property(mut vm, key) { return own }
		if direct_primitive_read() {
			if prototype := vm.realm().string_prototype {
				vm.record_compact_reference_read()
				return prototype.hinted_get(mut vm, key, left, hint)
			}
		}
		// The key is already converted; do not run its coercion hooks again.
		return Reference.for_value(left, key, none, strict).get_value(mut vm)
	}
	return vm.execute_property_read(left, right, strict)
}

@[inline]
fn (mut vm VM) record_direct_virtual_length(array bool) {
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.direct_virtual_lengths++
			if array { tier.activity.compact_reference_reads++ }
		}
	}
}

// A stable lexical hint can return the checked slot directly. Misses and
// uninitialized bindings use the ordinary lookup and exception paths.
@[inline]
fn (mut vm VM) checked_binding_hint_value(frame &ExecutionContext, coordinate &u32, name &Utf16String) Value {
	hint := unsafe { *coordinate }
	if hint == no_binding_hint { return js_special_empty_value() }
	binding := vm.hinted_binding_slot[ExecutionContext](frame.lexical_environment, hint, name)
	if binding == unsafe { nil } || !binding.initialized || binding.value.is_special_empty_value() {
		return js_special_empty_value()
	}
	return binding.value
}

@[inline]
fn (mut vm VM) interpreted_binding_hint(frame &ExecutionContext, coordinate &u32, name &Utf16String) Value {
	value := vm.checked_binding_hint_value(frame, coordinate, name)
	if !value.is_special_empty_value() {
		if mut tier := vm.native_tier {
			if tier.diagnostics {
				tier.activity.compact_reference_reads++
				tier.activity.interpreted_binding_hint_hits++
			}
		}
	}
	return value
}

const cache_binding_activity = os.getenv('VOX_LIBJS_CACHE_BINDING_ACTIVITY') != '0'

// Checking the lexical slot cannot run user code. All three counters
// belong to the same frame, including when diagnostics are disabled.
@[inline]
fn (mut vm VM) inline_interpreted_binding_hint(frame &ExecutionContext, executable &Executable, identifier u32, pc u32, frame_activity &NativeCodeActivity) Value {
	name := unsafe { &Utf16String(executable.identifier_table.data) + identifier }
	coordinate := executable.binding_hint(pc)
	if !cache_binding_activity {
		value := vm.interpreted_binding_hint(frame, coordinate, name)
		if !value.is_special_empty_value() {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.inline_interpreted_binding_hint_hits++ }
			}
		}
		return value
	}
	value := vm.checked_binding_hint_value(frame, coordinate, name)
	if !value.is_special_empty_value() {
		mut activity := vm.dispatch_activity(frame_activity)
		if activity != unsafe { nil } {
			activity.compact_reference_reads++
			activity.interpreted_binding_hint_hits++
			activity.inline_interpreted_binding_hint_hits++
		}
	}
	return value
}

fn (mut vm VM) execute_binding_read(instruction &Instruction, executable &Executable, hint_checked bool) !Value {
	is_typeof := instruction.op == .typeof_binding
	if instruction.target == global_binding_scope
		&& use_compact_reference_reads() && use_fast_binding_reads() {
		name := unsafe { &executable.identifier_table[instruction.identifier] }
		if global := vm.running_global_environment() {
			if value := vm.own_global_data_binding(global, *name) {
				vm.record_compact_reference_read()
				return vm.scoped_binding_read_result(value, is_typeof)
			}
		}
	}
	if instruction.target == static_binding_scope
		&& use_compact_reference_reads() && use_fast_binding_reads() {
		// Executable.validate() bounds every binding identifier.
		name := unsafe { &executable.identifier_table[instruction.identifier] }
		frame := vm.current_context()
		coordinate := executable.binding_hint(frame.program_counter)
		if !hint_checked {
			value := vm.interpreted_binding_hint(frame, coordinate, name)
			if !value.is_special_empty_value() { return vm.scoped_binding_read_result(value, is_typeof) }
		}
		resolved, _ := vm.resolve_compact_read_recording(*name, instruction.strict, false, is_typeof, coordinate)!
		return if is_typeof { vm.typeof_result(resolved) } else { resolved }
	}
	if use_compact_reference_reads() {
		value, _ := vm.resolve_compact_read(executable.get_identifier(instruction.identifier), instruction.strict, false, is_typeof)!
		return if is_typeof { vm.typeof_result(value) } else { value }
	}
	reference := vm.resolve_binding(executable.get_identifier(instruction.identifier),
		instruction.strict, none)!
	if is_typeof && reference.is_unresolvable() {
		return vm.typeof_result(js_undefined())
	} else {
		value := reference.get_value(mut vm)!
		return if is_typeof {
			vm.typeof_result(value)
		} else {
			value
		}
	}
}

@[inline]
fn (mut vm VM) scoped_binding_read_result(value Value, is_typeof bool) Value {
	if !is_typeof { return value }
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.typeof_binding_hint_hits++ }
	}
	return vm.typeof_result(value)
}

// GetIdentifierReference followed immediately by GetValue need not materialize
// a retained Reference. Keep HasBinding/GetBindingValue/WithBaseObject order;
// the environment remains live across arbitrary proxy and accessor callbacks.
fn (mut vm VM) resolve_compact_read(name Utf16String, strict bool, callee bool, allow_missing bool) !(Value, Value) {
	return vm.resolve_compact_read_recording(name, strict, callee, allow_missing, unsafe { nil })
}

// `coordinate`, when given, receives the declarative environment hops and
// binding index of a binding found without passing a non-declarative one.
fn (mut vm VM) resolve_compact_read_recording(name Utf16String, strict bool, callee bool, allow_missing bool, coordinate &u32) !(Value, Value) {
	initial := vm.current_context().lexical_environment or { panic('ResolveBinding: the running execution context has no lexical environment') }
	mut environment := ?Environment(initial)
	mut hops := u32(0)
	mut declarative_path := true
	for {
		mut current := environment or { break }
		if use_fast_binding_reads() {
			if mut current is FunctionEnvironment {
				if current.bindings.len == 0 {
					if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.empty_binding_environments_skipped++ } }
					environment = current.outer_environment()
					hops++
					continue
				}
				if use_direct_declarative_reads() {
					index := current.find_binding_index(name)
					if index >= 0 {
						value := current.get_binding_value_direct(mut vm, index)!
						vm.record_direct_declarative_binding_read()
						vm.record_compact_reference_read()
						record_binding_coordinate(coordinate, declarative_path, hops, index)
						return value, js_undefined()
					}
					environment = current.outer_environment()
					hops++
					continue
				}
			} else if mut current is DeclarativeEnvironment {
				if current.bindings.len == 0 {
					if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.empty_binding_environments_skipped++ } }
					environment = current.outer_environment()
					hops++
					continue
				}
				if use_direct_declarative_reads() {
					index := current.find_binding_index(name)
					if index >= 0 {
						value := current.get_binding_value_direct(mut vm, index)!
						vm.record_direct_declarative_binding_read()
						vm.record_compact_reference_read()
						record_binding_coordinate(coordinate, declarative_path, hops, index)
						return value, js_undefined()
					}
					environment = current.outer_environment()
					hops++
					continue
				}
			} else if mut current is ModuleEnvironment {
				if use_direct_declarative_reads() {
					index := current.DeclarativeEnvironment.find_binding_index(name)
					if index >= 0 {
						value := current.DeclarativeEnvironment.get_binding_value_direct(mut vm, index)!
						vm.record_compact_reference_read()
						if u32(index) < module_import_hint {
							record_binding_coordinate(coordinate, declarative_path, hops, index)
						}
						return value, js_undefined()
					}
					position := current.find_import_binding(name)
					if position >= 0 {
						value := current.import_value(mut vm, position)!
						vm.record_compact_reference_read()
						if u32(position) < module_import_hint {
							record_binding_coordinate(coordinate, declarative_path, hops, int(u32(position) | module_import_hint))
						}
						return value, js_undefined()
					}
					environment = current.outer_environment()
					hops++
					continue
				}
			} else if mut current is GlobalEnvironment {
				if value := vm.own_global_data_binding(current, name) {
					vm.record_compact_reference_read()
					return value, js_undefined()
				}
			}
		}
		exists, _ := current.has_binding(mut vm, name)!
		if exists {
			value := current.get_binding_value(mut vm, name, strict)!
			mut receiver := js_undefined()
			if callee { if base := current.with_base_object() { receiver = Value.from_object(base) } }
			vm.record_compact_reference_read()
			return value, receiver
		}
		// Object, global and other environments do not keep fixed positions.
		declarative_path = false
		environment = current.outer_environment()
		hops++
	}
	if allow_missing { return js_undefined(), js_undefined() }
	return vm.throw_error_type(.reference_error, .unknown_identifier, name.str())
}

fn (mut vm VM) execute_callee_read(instruction &Instruction, executable &Executable, hint_checked bool) !(Value, Value) {
	if instruction.target == global_binding_scope && use_compact_reference_reads()
		&& use_fast_binding_reads() {
		// An object environment's data binding: the global object is not a with base.
		name := unsafe { &executable.identifier_table[instruction.identifier] }
		if global := vm.running_global_environment() {
			if value := vm.own_global_data_binding(global, *name) {
				vm.record_compact_reference_read()
				return value, js_undefined()
			}
		}
	}
	if instruction.target == static_binding_scope && use_compact_reference_reads()
		&& use_fast_binding_reads() {
		// A declarative binding has no with-base receiver.
		name := unsafe { &executable.identifier_table[instruction.identifier] }
		frame := vm.current_context()
		coordinate := executable.binding_hint(frame.program_counter)
		if !hint_checked {
			value := vm.interpreted_binding_hint(frame, coordinate, name)
			if !value.is_special_empty_value() { return value, js_undefined() }
		}
		return vm.resolve_compact_read_recording(*name, instruction.strict, true, false, coordinate)
	}
	name := executable.get_identifier(instruction.identifier)
	if use_compact_reference_reads() { return vm.resolve_compact_read(name, instruction.strict, true, false) }
	reference := vm.resolve_binding(name, instruction.strict, none)!
	value := reference.get_value(mut vm)!
	mut receiver := js_undefined()
	if reference.is_property_reference() { receiver = reference.get_this_value() }
	else if reference.is_environment_reference() {
		if base := reference.base_environment_record().with_base_object() { receiver = Value.from_object(base) }
	}
	return value, receiver
}

fn (mut vm VM) execute_binding_creation(frame &ExecutionContext, instruction &Instruction,
	executable &Executable) !u32 {
	next := frame.program_counter + 1
	mut environment := frame.lexical_environment or { return error('Frame has no lexical environment') }
	name := executable.get_identifier(instruction.identifier)
	if instruction.op == .create_immutable_binding {
		environment.create_immutable_binding(mut vm, name, true)!
	} else {
		environment.create_mutable_binding(mut vm, name, false)!
	}
	return next
}

fn (mut vm VM) execute_binding_write(instruction &Instruction, executable &Executable, value Value) ! {
	if instruction.op == .set_variable {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.direct_variable_write_steps++ }
		}
		return vm.execute_variable_write(vm.current_context(), instruction, executable, value, true)
	}
	name := executable.get_identifier(instruction.identifier)
	initialize := instruction.op == .initialize_binding
	if retain_bound_call_environments { vm.expose_current_call_environment() }
	if !reference_binding_writes {
		return vm.put_binding_in_frame(name, value, instruction.strict, initialize)
	}
	reference := vm.resolve_binding_in_frame(name, instruction.strict, none)!
	if initialize {
		return reference.initialize_referenced_binding(mut vm, value, .normal)
	}
	return reference.put_value(mut vm, value)
}

fn (mut vm VM) execute_variable_write(frame &ExecutionContext, instruction &Instruction,
	executable &Executable, value Value, use_hint bool) ! {
	name := &executable.identifier_table[instruction.identifier]
	mut environment := frame.variable_environment or { return error('Frame has no variable environment') }
	if use_hint && executable.binding_hints.len == executable.instructions.len {
		// Hoists write to the variable environment even when the current
		// lexical environment differs. Share the existing instruction table
		// when reads already allocated it, and validate the live own binding.
		mut declarative := native_declarative_binding_environment(environment)
		if declarative != unsafe { nil } && !declarative.permanently_screwed_by_eval {
			coordinate := executable.binding_hint(frame.program_counter)
			index := unsafe { *coordinate }
			if index <= binding_hint_index_mask {
				mut binding := declarative.hinted_binding(int(index), name)
				if binding != unsafe { nil } && binding.initialized && binding.mutable_ {
					binding.value = value
					if mut tier := vm.native_tier {
						if tier.diagnostics { tier.activity.variable_write_hint_hits++ }
					}
					return
				}
			}
			resolved := declarative.find_binding_index(*name)
			if resolved >= 0 {
				record_binding_coordinate(coordinate, true, 0, resolved)
				return declarative.set_mutable_binding_direct(mut vm, resolved, value, instruction.strict)
			}
		}
	}
	if instruction.annex_b && environment.is_global_environment() {
		global := unsafe { &GlobalEnvironment(environment_identity(environment)) }
		if global.has_lexical_declaration(*name) || !global.can_declare_global_function(*name) { return }
	}
	return environment.set_mutable_binding(mut vm, *name, value, instruction.strict)
}

fn (mut vm VM) execute_native_binding_write(frame &ExecutionContext, instruction &Instruction,
	executable &Executable, argument_slot u32, pc u32) !u32 {
	value := frame.checked_dispatch_value(argument_slot)!
	if value.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	vm.execute_binding_write(instruction, executable, value)!
	return pc + 1
}

fn (mut vm VM) execute_native_property_write(frame &ExecutionContext, instruction &Instruction,
	executable &Executable, slots &OperandSlots, pc u32) !u32 {
	left_slot, key_slot, source_slot := if slots != unsafe { nil } {
		u32(slots.lhs), u32(slots.rhs), u32(slots.src)
	} else {
		instruction.lhs.validated_slot(executable), instruction.rhs.validated_slot(executable),
			instruction.src.validated_slot(executable)
	}
	length := u64(frame.values.len)
	if u64(left_slot) >= length || u64(key_slot) >= length || u64(source_slot) >= length {
		return error('Bytecode frame value index out of range')
	}
	values := unsafe { &Value(frame.values.data) }
	left, right, source := unsafe { values[left_slot] }, unsafe { values[key_slot] }, unsafe { values[source_slot] }
	if u64(left.bits) == value_empty_bits || u64(right.bits) == value_empty_bits
		|| u64(source.bits) == value_empty_bits {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	// Key coercion and setters can replace the active frame's value storage.
	vm.execute_normal_property_write(instruction, executable, left, right, source)!
	return pc + 1
}

fn (mut vm VM) execute_native_this_read(mut frame ExecutionContext, destination u32, pc u32) !u32 {
	value := vm.resolve_this_binding()!
	frame.store_dispatch_value(destination, value)!
	return pc + 1
}

fn (mut vm VM) execute_native_in(mut frame ExecutionContext, slots &OperandSlots, pc u32) !u32 {
	length := u64(frame.values.len)
	if u64(slots.lhs) >= length || u64(slots.rhs) >= length {
		return error('Bytecode frame value index out of range')
	}
	values := unsafe { &Value(frame.values.data) }
	left, right := unsafe { values[slots.lhs] }, unsafe { values[slots.rhs] }
	if left.is_special_empty_value() || right.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	result := in_operator(mut vm, left, right)!
	frame.store_dispatch_value(u32(slots.dst), result)!
	return pc + 1
}

fn (mut vm VM) execute_native_addition(mut frame ExecutionContext, instruction &Instruction,
	executable &Executable, slots &OperandSlots, pc u32) !u32 {
	left_slot, right_slot, destination := if slots != unsafe { nil } {
		u32(slots.lhs), u32(slots.rhs), u32(slots.dst)
	} else {
		instruction.lhs.validated_slot(executable), instruction.rhs.validated_slot(executable),
			instruction.dst.validated_slot(executable)
	}
	length := u64(frame.values.len)
	if u64(left_slot) >= length || u64(right_slot) >= length {
		return error('Bytecode frame value index out of range')
	}
	values := unsafe { &Value(frame.values.data) }
	left, right := unsafe { values[left_slot] }, unsafe { values[right_slot] }
	if u64(left.bits) == value_empty_bits || u64(right.bits) == value_empty_bits {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	result := add(mut vm, left, right)!
	// Either ToPrimitive call can reenter the VM and replace frame storage.
	frame.store_dispatch_value(destination, result)!
	return pc + 1
}

fn (mut vm VM) execute_native_dynamic(instruction &Instruction, executable &Executable) !u32 {
	mut frame := vm.current_context()
	next := frame.program_counter + 1
	// run_executable() has already validated these operands. Keep the live
	// frame bounds check, including the store after a call or getter returns.
	if instruction.op == .get_callee_and_this {
		value, receiver := vm.execute_callee_read(instruction, executable, false)!
		frame.store_dispatch_value(instruction.dst.validated_slot(executable), value)!
		frame.store_dispatch_value(instruction.rhs.validated_slot(executable), receiver)!
		return next
	}
	mut left := js_undefined()
	mut right := js_undefined()
	if instruction.op in [.call, .construct, .super_construct, .get_property] {
		left = frame.checked_dispatch_value(instruction.lhs.validated_slot(executable))!
		if left.is_special_empty_value() { return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand') }
		if instruction.op in [.call, .get_property] {
			right = frame.checked_dispatch_value(instruction.rhs.validated_slot(executable))!
			if right.is_special_empty_value() { return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand') }
		}
	}
	result := match instruction.op {
		.call, .construct, .super_construct { vm.execute_call_instruction(instruction, executable, left, right)! }
		.get_property { vm.execute_property_read(left, right, instruction.strict)! }
		else { vm.execute_binding_read(instruction, executable, false)! }
	}
	frame.store_dispatch_value(instruction.dst.validated_slot(executable), result)!
	return next
}

// Keep an explicit buffer-length check as well as Operand.slot's checked layout.
// Typed pointer access avoids the generic array setter and its out-of-line
// element copy. No pointer survives a call or a buffer replacement.
@[inline]
fn (frame &ExecutionContext) checked_dispatch_value(slot u32) !Value {
	if u64(slot) >= u64(frame.values.len) { return error('Bytecode frame value index out of range') }
	return unsafe { (&Value(frame.values.data))[slot] }
}

@[inline]
fn (mut frame ExecutionContext) store_dispatch_value(slot u32, value Value) ! {
	if u64(slot) >= u64(frame.values.len) { return error('Bytecode frame value index out of range') }
	unsafe { (&Value(frame.values.data))[slot] = value }
}
