// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const scan_call_argument_suffixes = os.getenv('VOX_LIBJS_SCAN_CALL_ARGUMENT_SUFFIXES') == '1'

// Call/New and optional calls share ArgumentListEvaluation. The callee and
// Reference receiver have already been retained before arguments are evaluated.
// Spread reuses ordered iterator bytecode, preserving the original abrupt
// completion and the native tier's shared execution budget.
fn (mut generator BytecodeGenerator) emit_call_arguments(mut vm VM, destination Operand, callee Operand, receiver Operand, arguments []CallArgument, construct bool) ! {
	// Index the arguments: `any(it...)` and `for x in` copy each CallArgument.
	mut has_spread := false
	for index in 0 .. arguments.len {
		if arguments[index].is_spread {
			has_spread = true
			break
		}
	}
	if has_spread {
		array := generator.arguments_array(mut vm, arguments)!
		generator.emit(Instruction{op: if construct { OpCode.construct_with_array } else { OpCode.call_with_array }, dst: destination, lhs: callee, rhs: receiver, src: array})
		return
	}
	mut operands := []Operand{cap: arguments.len}
	// Only an argument read directly from a local needs a suffix check.
	// Its value must be copied if a later argument might change it.
	mut last_assignment := arguments.len
	for index in 0 .. arguments.len {
		value := unsafe { &arguments[index].value }
		if scan_call_argument_suffixes {
			operands << if arguments_might_contain_assignment(arguments, index + 1) {
				generator.expression(mut vm, value)!
			} else {
				generator.immediate_value(mut vm, value)!
			}
			continue
		}
		if local := generator.in_place_register(value) {
			if last_assignment == arguments.len {
				// Spread already took the iterator path. Search once from the
				// end, stopping before the current argument.
				last_assignment = index
				for later := arguments.len - 1; later > index; later-- {
					if might_contain_assignment(unsafe { &arguments[later].value }) {
						last_assignment = later
						break
					}
				}
			}
			if index >= last_assignment {
				operands << local
				continue
			}
		}
		operands << generator.expression(mut vm, value)!
	}
	generator.emit(Instruction{op: if construct { OpCode.construct } else { OpCode.call }, dst: destination, lhs: callee, rhs: receiver, arguments: generator.argument_list(operands)})
}

// The operands of an instruction that is emitted next.
fn (mut generator BytecodeGenerator) argument_list(operands []Operand) InstructionArguments {
	offset := u32(generator.executable.argument_operands.len)
	for operand in operands {
		push_compiler_output(mut generator.executable.argument_operands, operand, generator.output_storage)
	}
	return InstructionArguments{offset: offset, len: u32(operands.len)}
}
