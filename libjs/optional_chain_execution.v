// SPDX-License-Identifier: BSD-2-Clause
module libjs

// codegen.rs::generate_optional_chain: retain both the value and Reference's
// receiver. Parentheses terminate short-circuiting but preserve a method's this.
fn (mut generator BytecodeGenerator) call_reference(mut vm VM, expression &Expression) !(Operand, Operand) {
	return generator.call_reference_retained(mut vm, expression, true)
}

// `retained`: the callee and receiver outlive argument evaluation that may
// assign this frame's locals, so they need their own registers.
fn (mut generator BytecodeGenerator) call_reference_retained(mut vm VM, expression &Expression, retained bool) !(Operand, Operand) {
	if expression.kind.tag == .optional_chain {
		return generator.optional_chain_reference(mut vm, expression, false)
	}
	if expression.kind.tag == .member {
		base, key := generator.member_reference_retained(mut vm, expression, retained)!
		value := generator.temporary()
		generator.emit(Instruction{ op: member_property_opcode(expression, .get_property), dst: value, lhs: base, rhs: key, strict: generator.strict })
		if object := expression.kind.object() {
			if object.kind.tag == .super_expr {
				receiver := generator.temporary()
				generator.emit(Instruction{op: .get_super_this, dst: receiver, lhs: base})
				return value, receiver
			}
		}
		return value, base
	}
	if expression.kind.tag == .identifier_expr {
		if local := generator.expression_register(expression) {
			if !retained && !copy_local_reads { return local, generator.constant(js_undefined()) }
			value := generator.temporary()
			generator.emit(Instruction{op: .mov, dst: value, lhs: local})
			return value, generator.constant(js_undefined())
		}
		value, receiver := generator.temporary(), generator.temporary()
		generator.emit(Instruction{
			op:         .get_callee_and_this
			dst:        value
			rhs:        receiver
			target:     static_binding_target(expression)
			identifier: generator.identifier(identifier_name(expression)!)
			strict:     generator.strict
		})
		return value, receiver
	}
	return generator.expression(mut vm, expression)!, generator.constant(js_undefined())
}

fn (mut generator BytecodeGenerator) optional_chain_reference(mut vm VM, expression &Expression, deleting bool) !(Operand, Operand) {
	generator.check_compile_stack()!
	chain := expression.kind.optional_chain_data() or { return error('Optional chain has no references') }
	if chain.references.len == 0 { return error('Optional chain has no references') }
	initial, initial_receiver := generator.call_reference(mut vm, &chain.base)!
	value, receiver := generator.temporary(), generator.temporary()
	generator.emit(Instruction{ op: .mov, dst: value, lhs: initial })
	generator.emit(Instruction{ op: .mov, dst: receiver, lhs: initial_receiver })
	mut exits := []u32{}
	for index, reference in chain.references {
		optional := match reference {
			OptionalChainCall { reference.mode == .optional }
			OptionalChainComputedRef { reference.mode == .optional }
			OptionalChainMemberRef { reference.mode == .optional }
			OptionalChainPrivateMemberRef { reference.mode == .optional }
		}
		if optional { exits << generator.emit(Instruction{ op: .jump_if_nullish, lhs: value }) }
		if reference is OptionalChainCall {
			generator.emit_call_arguments(mut vm, value, value, receiver, reference.arguments, false)!
			generator.emit(Instruction{ op: .mov, dst: receiver, lhs: generator.constant(js_undefined()) })
		} else {
			key := match reference {
				OptionalChainComputedRef { generator.expression(mut vm, &reference.expression)! }
				OptionalChainMemberRef {
					generator.constant(Value.from_string(vm.create_string(reference.identifier.name)))
				}
				OptionalChainPrivateMemberRef { generator.constant(Value.from_string(vm.create_string(reference.private_identifier.name))) }
				else { return generator.unsupported('optional-chain reference') }
			}
			generator.emit(Instruction{ op: .mov, dst: receiver, lhs: value })
			generator.emit(Instruction{
				op:     if reference is OptionalChainPrivateMemberRef { OpCode.get_private } else if deleting && index == chain.references.len - 1 {
					OpCode.delete_property
				} else {
					OpCode.get_property
				}
				dst:    value
				lhs:    value
				rhs:    key
				strict: generator.strict
			})
		}
	}
	if deleting {
		if chain.references.last() is OptionalChainCall {
			generator.emit(Instruction{ op: .mov, dst: value, lhs: generator.constant(Value.from_bool(true)) })
		}
	}
	end := generator.emit(Instruction{ op: .jump })
	for exit in exits { generator.patch(exit) }
	generator.emit(Instruction{ op: .mov, dst: value, lhs: generator.constant(if deleting {
		Value.from_bool(true)
	} else {
		js_undefined()
	}) })
	generator.emit(Instruction{ op: .mov, dst: receiver, lhs: generator.constant(js_undefined()) })
	generator.patch(end)
	return value, receiver
}
