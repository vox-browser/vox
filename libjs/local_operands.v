module libjs

import os

// Same-binary control: copy every local read and statement completion again.
const copy_local_reads = os.getenv('VOX_LIBJS_COPY_LOCAL_READS') != ''
const copy_assignment_nodes = os.getenv('VOX_LIBJS_COPY_ASSIGNMENT_NODES') == '1'
// The archive's matched cold launches compiled more bodies and used more
// total instructions with this shortcut enabled.
const skip_unused_bytecode_assignment_scans = os.getenv('VOX_LIBJS_SKIP_UNUSED_BYTECODE_ASSIGNMENT_SCANS') == '1'

// codegen.rs returns an uncaptured local's operand instead of copying it into a
// register. A register binding is never captured by a closure, eval or with, so
// only assignments and updates evaluated by this function's own bytecode can
// change it. Each caller below consumes the operand before evaluating anything
// that might_contain_assignment() admits, preserving left-to-right reads.

// codegen.rs::might_contain_assignment_expression, extended to calls: a callee
// runs other functions' code, which cannot reach this frame's register bindings.
fn might_contain_assignment(expression &Expression) bool {
	// The caller keeps the parsed tree alive for the entire walk. Borrow its
	// node so calling the pointer-receiver accessors does not promote a copy.
	borrowed := unsafe { &expression.kind }
	kind := if copy_assignment_nodes {
		copy_assignment_kind(borrowed)
	} else { borrowed }
	return match kind.tag {
		.numeric_literal, .string_literal, .boolean_literal, .null_literal, .identifier_expr,
		.this_expr, .function_expr {
			false
		}
		.unary {
			operand := kind.operand() or { return true }
			might_contain_assignment(operand)
		}
		.binary, .logical {
			lhs := kind.lhs() or { return true }
			rhs := kind.rhs() or { return true }
			might_contain_assignment(lhs) || might_contain_assignment(rhs)
		}
		.member {
			object := kind.object() or { return true }
			if object.kind.tag == .super_expr { return true }
			if might_contain_assignment(object) { return true }
			if !kind.computed { return false }
			property := kind.rhs() or { return true }
			might_contain_assignment(property)
		}
		.call, .new_expr {
			data := kind.call_data() or { return true }
			if data.callee.kind.tag == .super_expr || might_contain_assignment(&data.callee) {
				return true
			}
			arguments_might_contain_assignment(data.arguments, 0)
		}
		else {
			true
		}
	}
}

// Preserve the old heap allocation in the control. Keep its allocator setup
// out of the recursive walk used by the default policy.
@[noinline]
fn copy_assignment_kind(kind &ExpressionKind) &ExpressionKind {
	return unsafe { &ExpressionKind(memdup(kind, int(sizeof(ExpressionKind)))) }
}

fn arguments_might_contain_assignment(arguments []CallArgument, start int) bool {
	for index in start .. arguments.len {
		if arguments[index].is_spread || might_contain_assignment(&arguments[index].value) {
			return true
		}
	}
	return false
}

// A function body's statement completions are unobservable.
fn (generator &BytecodeGenerator) drops_completions() bool {
	return generator.function_body && !copy_local_reads
}

// A local read in place by the next instruction.
fn (mut generator BytecodeGenerator) in_place_register(expression &Expression) ?Operand {
	if copy_local_reads { return none }
	return generator.expression_register(expression)
}

// The value of an expression whose operand the next instruction consumes.
fn (mut generator BytecodeGenerator) immediate_value(mut vm VM, expression &Expression) !Operand {
	if local := generator.in_place_register(expression) { return local }
	return generator.expression(mut vm, expression)
}

// An operand read before `later` is evaluated, then consumed afterwards.
fn (mut generator BytecodeGenerator) value_before(mut vm VM, expression &Expression, later &Expression) !Operand {
	if !skip_unused_bytecode_assignment_scans {
		if !might_contain_assignment(later) { return generator.immediate_value(mut vm, expression) }
	} else if local := generator.in_place_register(expression) {
		if !might_contain_assignment(later) { return local }
	} else {
		vm.record_skipped_assignment_scan()
	}
	return generator.expression(mut vm, expression)
}

@[inline]
fn (mut vm VM) record_skipped_assignment_scan() {
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.compiler_unused_assignment_scans_skipped++ }
	}
}

// A temporary register written by the expression that produced it. Nothing
// else writes it before the enclosing expression consumes it.
fn (generator &BytecodeGenerator) is_expression_temporary(operand Operand) bool {
	if copy_local_reads { return false }
	kind := operand.operand_type() or { return false }
	return kind == .register && operand.index() >= reserved_register_count
}

// VOX_LIBJS_IN_PLACE_DISCARDED_UPDATES=0 compiles every ++/-- through a
// numeric copy of the old value.
const in_place_discarded_updates = os.getenv('VOX_LIBJS_IN_PLACE_DISCARDED_UPDATES') != '0'

$if test {
	__global in_place_discarded_updates_disabled_for_test bool
}

@[inline]
fn updates_discarded_locals_in_place() bool {
	$if test { if in_place_discarded_updates_disabled_for_test { return false } }
	return in_place_discarded_updates
}

// An expression evaluated only for its effects. `x++`, `++x`, `x--` and
// `--x` on a writable register local then update it in place: increment and
// decrement apply ToNumeric themselves, and no old value is needed.
fn (mut generator BytecodeGenerator) discarded_expression(mut vm VM, expression &Expression) !Operand {
	if updates_discarded_locals_in_place() && expression.kind.tag == .update {
		if operand := expression.kind.argument() {
			if identifier := operand.kind.identifier() {
				if !identifier.is_inside_with && generator.in_place_register(operand) != none {
					// A constant or uninitialized lexical is rejected here and
					// the function compiles again with it in the environment.
					if local := generator.identifier_register_access(identifier, true) {
						previous_range := generator.range
						generator.range = expression.range
						defer { generator.range = previous_range }
						generator.emit(Instruction{
							op:  if expression.kind.update_op == .increment { OpCode.increment } else { OpCode.decrement }
							dst: local
							lhs: local
						})
						return local
					}
				}
			}
		}
	}
	if updates_discarded_locals_in_place() && expression.kind.tag == .assignment
		&& expression.kind.assignment_op !in [.assignment, .and_assignment, .or_assignment, .nullish_assignment] {
		// `x op= y` on a writable register local reads x when the operation
		// runs; with no assignment inside y that is the value read before y,
		// as the copying form already assumes.
		if target := expression.kind.lhs() {
			if identifier := target.kind.identifier() {
				if rhs := expression.kind.rhs() {
					if !identifier.is_inside_with && !might_contain_assignment(rhs)
						&& generator.in_place_register(target) != none {
						if local := generator.identifier_register_access(identifier, true) {
							previous_range := generator.range
							generator.range = expression.range
							defer { generator.range = previous_range }
							right := generator.immediate_value(mut vm, rhs)!
							generator.emit(Instruction{ op: compound_assignment_opcode(expression.kind.assignment_op)!, dst: local, lhs: local, rhs: right })
							return local
						}
					}
				}
			}
		}
	}
	return generator.expression(mut vm, expression)
}
