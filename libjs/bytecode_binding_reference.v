// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform

const compact_bytecode_binding_references = os.getenv('VOX_LIBJS_COMPACT_BYTECODE_BINDING_REFERENCES') == '1'
const retained_binding_slots = os.getenv('VOX_LIBJS_RETAINED_BINDING_SLOTS') != '0'
const direct_binding_reference_dispatch = os.getenv('VOX_LIBJS_DIRECT_BINDING_REFERENCES') != '0'

fn (mut vm VM) resolve_bytecode_binding_reference(instruction &Instruction, executable &Executable) !Value {
	name := executable.get_identifier(instruction.identifier)
	if instruction.target == global_binding_scope {
		// A statically global strict reference is either in this realm's
		// global environment or unresolvable.
		environment := vm.running_global_environment() or { return error('Missing global environment') }
		resolved, _ := environment.has_binding(mut vm, name)!
		return Value.from_bool(resolved)
	}
	if compact_bytecode_binding_references {
		return vm.retain_bytecode_binding_reference(name, instruction.strict)
	}
	reference := vm.resolve_binding(name, instruction.strict, none)!
	return value_from_cell(voidptr(&Reference{...reference}))
}

fn (mut vm VM) access_bytecode_binding_reference(instruction &Instruction, executable &Executable, base Value, value Value) !Value {
	writing := instruction.op == .put_binding_reference
	if writing && instruction.target == global_binding_scope {
		if !base.is_boolean() {
			return vm.throw_error(.internal_error, 'Invalid global binding reference')
		}
		name := executable.get_identifier(instruction.identifier)
		if !base.as_bool() {
			return vm.throw_error_type(.reference_error, .unknown_identifier, name.str())
		}
		mut environment := vm.running_global_environment() or { return error('Missing global environment') }
		environment.set_mutable_binding(mut vm, name, value, instruction.strict)!
		return Value{}
	}
	if base.tag() != .binding_reference {
		return vm.throw_error(.internal_error, 'Invalid binding reference')
	}
	if compact_bytecode_binding_references {
		reference := unsafe { &BytecodeBindingReference(base.bits) }
		if !writing { return reference.get_value(mut vm) }
		reference.put_value(mut vm, value)!
	} else {
		reference := unsafe { &Reference(base.cell()) }
		if !writing { return reference.read_retained_binding(mut vm) }
		reference.write_retained_binding(mut vm, value)!
	}
	return Value{}
}

// The caller charged the opcode and published the PC. The operation can
// reenter through an environment hook, so the result uses the live frame.
fn (mut vm VM) execute_bytecode_binding_reference(mut frame ExecutionContext, instruction &Instruction,
	executable &Executable, slots &OperandSlots) !u32 {
	next := frame.program_counter + 1
	compact := slots != unsafe { nil }
	mut result := Value{}
	if instruction.op == .get_binding_reference {
		result = vm.resolve_bytecode_binding_reference(instruction, executable)!
	} else {
		left := if compact { u32(slots.lhs) } else { instruction.lhs.validated_slot(executable) }
		base := frame.checked_dispatch_value(left)!
		writing := instruction.op == .put_binding_reference
		value := if writing {
			right := if compact { u32(slots.rhs) } else { instruction.rhs.validated_slot(executable) }
			frame.checked_dispatch_value(right)!
		} else {
			Value{}
		}
		if base.is_special_empty_value() || value.is_special_empty_value() {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
		}
		result = vm.access_bytecode_binding_reference(instruction, executable, base, value)!
		if writing { return next }
	}
	destination := if compact { u32(slots.dst) } else { instruction.dst.validated_slot(executable) }
	frame.store_dispatch_value(destination, result)!
	return next
}

// The reference owns the environment selected before the right-hand side.
// Resolve its saved index against live bindings, including after reentry or
// suspension. Module imports and other environment kinds use their hooks.
@[inline]
fn (reference &Reference) retained_declarative_binding() &DeclarativeBinding {
	if reference.base_type != .environment || reference.name.kind != .string_key
		|| reference.name.string_value == unsafe { nil } {
		return unsafe { platform.null_reference[DeclarativeBinding]() }
	}
	coordinate := reference.environment_coordinate or { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	environment := reference.base_environment or { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	ordinary := native_declarative_binding_environment(environment)
	declarative := if ordinary != unsafe { nil } {
		ordinary
	} else {
		address := environment_identity(environment)
		if environment !is ModuleEnvironment || address == unsafe { nil } { return unsafe { platform.null_reference[DeclarativeBinding]() } }
		module_environment := unsafe { &ModuleEnvironment(address) }
		// HasBinding supplies an index only for a module's own binding.
		&module_environment.DeclarativeEnvironment
	}
	if u64(coordinate.index) >= u64(declarative.bindings.len) { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	binding := unsafe { &DeclarativeBinding(declarative.bindings.data) + coordinate.index }
	name := reference.name.string_value
	if binding.deleted || binding.name.count != name.count
		|| !utf16_spans_equal(binding.name.units, name.units, name.count) { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	return binding
}

fn (reference &Reference) read_retained_binding(mut vm VM) !Value {
	if retained_binding_slots {
		binding := reference.retained_declarative_binding()
		if binding != unsafe { nil } && binding.initialized {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.retained_binding_slot_reads++ }
			}
			return binding.value
		}
	}
	return reference.get_value(mut vm)
}

fn (reference &Reference) write_retained_binding(mut vm VM, value Value) ! {
	if retained_binding_slots {
		mut binding := reference.retained_declarative_binding()
		if binding != unsafe { nil } && binding.initialized && binding.mutable_ {
			binding.value = value
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.retained_binding_slot_writes++ }
			}
			return
		}
	}
	return reference.put_value(mut vm, value)
}

// A retained identifier reference has an environment or an unresolvable
// base. It holds the selected environment across the RHS, which may call
// author code or suspend this frame. The name owns its UTF-16 backing through
// the copied string header and needs no PropertyName until a global write.
@[heap]
struct BytecodeBindingReference {
	value_tag ValueTag = .binding_reference
	name Utf16String
	environment ?Environment
	strict bool
}

fn (mut vm VM) retain_bytecode_binding_reference(name Utf16String, strict bool) !Value {
	vm.expose_current_call_environment()
	mut current := ?Environment(vm.current_context().lexical_environment or {
		panic('ResolveBinding: the running execution context has no lexical environment')
	})
	for {
		environment := current or { break }
		exists, _ := environment.has_binding(mut vm, name)!
		if exists { break }
		current = environment.outer_environment()
	}
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.compact_binding_references++ }
	}
	return value_from_cell(voidptr(&BytecodeBindingReference{name: name, environment: current, strict: strict}))
}

fn (reference &BytecodeBindingReference) get_value(mut vm VM) !Value {
	mut environment := reference.environment or {
		return vm.throw_error_type(.reference_error, .unknown_identifier, reference.name.str())
	}
	return environment.get_binding_value(mut vm, reference.name, reference.strict)
}

fn (reference &BytecodeBindingReference) put_value(mut vm VM, value Value) ! {
	if mut environment := reference.environment {
		return environment.set_mutable_binding(mut vm, reference.name, value, reference.strict)
	}
	if reference.strict {
		return vm.throw_error_type(.reference_error, .unknown_identifier, reference.name.str())
	}
	mut global := vm.get_global_object()
	global.set(mut vm, PropertyName.from_utf16(reference.name), value, .no)!
}
