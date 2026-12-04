// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const compact_bytecode_binding_references = os.getenv('VOX_LIBJS_COMPACT_BYTECODE_BINDING_REFERENCES') != '0'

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
