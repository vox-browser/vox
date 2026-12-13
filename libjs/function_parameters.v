// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const borrow_rest_argument_spans = os.getenv('VOX_LIBJS_BORROW_REST_ARGUMENT_SPANS') != '0'
const direct_function_body_entry = os.getenv('VOX_LIBJS_DIRECT_FUNCTION_BODY_ENTRY') != '0'
const fuse_function_body_bindings = os.getenv('VOX_LIBJS_FUSE_FUNCTION_BODY_BINDINGS') != '0'

// With actual arguments backed by the current frame, CreateArrayFromList
// can copy them directly into its own property storage. No author code runs
// during that copy, so the view is only needed while the frame is live.
fn (mut vm VM) create_rest_arguments(frame &ExecutionContext, first u32) !&ArrayObject {
	end := frame.passed_argument_count
	if first < end && borrow_rest_argument_spans && use_fresh_array_storage()
		&& end <= frame.argument_count && u64(frame.argument_count) <= u64(frame.values.len) {
		count := end - first
		// Match the existing per-argument charges. Keep its error path when
		// the budget would run out before all arguments have been processed.
		if !vm.instruction_budget_active || vm.instruction_budget >= u64(count) {
			if vm.instruction_budget_active { vm.instruction_budget -= u64(count) }
			offset := frame.arguments_offset() + int(first)
			values := unsafe {
				array{
					data: &Value(frame.values.data) + offset
					len: int(count)
					cap: int(count)
					element_size: int(sizeof(Value))
					flags: .nofree | .nogrow
				}
			}
			if mut tier := vm.native_tier {
				if tier.diagnostics {
					tier.activity.rest_argument_spans++
					tier.activity.rest_argument_span_values += u64(count)
				}
			}
			realm := vm.realm()
			return ArrayObject.create_from(mut vm, realm, values, realm.array_prototype_record())
		}
	}
	mut values := []Value{}
	for index := first; index < end; index++ {
		vm.consume_execution_budget()!
		values << frame.argument(index)
	}
	realm := vm.realm()
	return ArrayObject.create_from(mut vm, realm, values, realm.array_prototype_record())
}

// ECMAScriptFunctionObject.cpp::FunctionDeclarationInstantiation and the
// upstream bytecode parameter initialization. Non-simple lists initialize in
// order with all names initially in the TDZ. A separate body environment keeps
// body var/functions invisible to closures created by parameter expressions.
fn (data &JsFunctionData) simple_parameters() bool {
	if data.released { return data.released_simple_parameters }
	for parameter in data.parameters {
		if parameter.binding !is IdentifierBinding || parameter.default_value != none || parameter.is_rest { return false }
	}
	return true
}

fn parameter_bound_names(parameter FunctionParameter) []Utf16String {
	if parameter.binding is IdentifierBinding { return [*parameter.binding.identifier.name] }
	mut names := []Utf16String{}
	collect_pattern_names((parameter.binding as BindingPatternBinding).pattern, mut names)
	return names
}

fn (mut generator BytecodeGenerator) initialize_function_parameters(mut vm VM, data &JsFunctionData) ! {
	for index, parameter in data.parameters {
		value := generator.temporary()
		generator.emit(Instruction{op: if parameter.is_rest { OpCode.get_rest_arguments } else { OpCode.get_argument }, dst: value, identifier: u32(index)})
		if initializer := parameter.default_value {
			missing := generator.temporary()
			generator.emit(Instruction{op: .strict_equals, dst: missing, lhs: value, rhs: generator.constant(js_undefined())})
			skip := generator.emit(Instruction{op: .jump_if_false, lhs: missing})
			mut initial := Operand{}
			if initializer.kind.tag == .function_expr && parameter.binding is IdentifierBinding
				&& generator.executable.parsed_source.function_table.get(initializer.kind.function_id).name == none {
				name := parameter.binding.identifier.name
				initial = generator.temporary()
				generator.emit(Instruction{op: .new_function_with_name, dst: initial, identifier: initializer.kind.function_id.id, lhs: generator.constant(Value.from_string(vm.create_string(name)))})
			} else { initial = generator.expression(mut vm, initializer)! }
			generator.emit(Instruction{op: .mov, dst: value, lhs: initial})
			generator.patch(skip)
		}
		if parameter.binding is IdentifierBinding {
			generator.store_declared_binding(parameter.binding.identifier, value, true)
		} else {
			generator.binding_pattern(mut vm, (parameter.binding as BindingPatternBinding).pattern, value, true)!
		}
	}
	generator.emit(Instruction{op: .enter_function_body})
}

fn enter_function_body(mut vm VM, mut frame ExecutionContext, executable &Executable, use_parameter_slot bool) ! {
	mut parameters := frame.lexical_environment or { return error('Missing parameter environment') }
	mut body := DeclarativeEnvironment.create(parameters)
	if !keep_call_binding_allocations && executable.global_bindings.len > 0 {
		body.bindings = []DeclarativeBinding{cap: executable.global_bindings.len}
	}
	parameter_record := if use_parameter_slot && executable.global_bindings.len > 0 {
		native_declarative_binding_environment(parameters)
	} else { unsafe { &DeclarativeEnvironment(nil) } }
	for binding in executable.global_bindings {
		mut value := js_undefined()
		if parameter_record != unsafe { nil } {
			// No author callback separates the declarative lookup from the read.
			// Read the live slot so an uninitialized binding still throws.
			index := parameter_record.find_binding_index(binding.name)
			if index >= 0 { value = parameter_record.get_binding_value_direct(mut vm, index)! }
		} else {
			has, _ := parameters.has_binding(mut vm, binding.name)!
			if has { value = parameters.get_binding_value(mut vm, binding.name, false)! }
		}
		if use_parameter_slot && fuse_function_body_bindings && !value.is_special_empty_value()
			&& (body.bindings.len == 0 || body.find_binding_index(binding.name) < 0) {
			body.append_initialized_mutable_binding(binding.name, value)
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.fused_function_body_bindings++ }
			}
			continue
		}
		body.create_mutable_binding(mut vm, binding.name, false)!
		body.initialize_binding(mut vm, binding.name, value, .normal)!
	}
	frame.lexical_environment = Environment(body)
	frame.variable_environment = Environment(body)
}

fn (mut vm VM) execute_native_function_body_entry(mut frame ExecutionContext, executable &Executable, pc u32) !u32 {
	enter_function_body(mut vm, mut frame, executable, true)!
	return pc + 1
}
