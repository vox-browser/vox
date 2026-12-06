module libjs

fn validation_fixture() &Executable {
	return &Executable{
		registers_and_locals_count: 6
		constants:                  [Value.from_i32(42)]
		bytecode_length:            2
		instructions:               [
			Instruction{ op: .mov, dst: Operand.register(5), lhs: Operand.constant(0) },
			Instruction{ op: .end, lhs: Operand.register(5) },
		]
	}
}

fn warm_validation(executable &Executable) ! {
	executable.validate(0)!
	executable.validate(0)!
	executable.validate(0)!
	assert executable.validation_snapshot != none
}

fn test_saved_validation_shape_matches_each_live_layout_field() {
	executable := validation_fixture()
	shape := executable.validation_shape(4)
	assert shape.matches(executable, 4)
	for changed in [
		ValidationShape{...shape, arguments: shape.arguments + 1},
		ValidationShape{...shape, registers: shape.registers + 1},
		ValidationShape{...shape, local_base: shape.local_base + 1},
		ValidationShape{...shape, bytecode_length: shape.bytecode_length + 1},
		ValidationShape{...shape, instructions: shape.instructions + 1},
		ValidationShape{...shape, constants: shape.constants + 1},
		ValidationShape{...shape, locals: shape.locals + 1},
		ValidationShape{...shape, identifiers: shape.identifiers + 1},
		ValidationShape{...shape, functions: shape.functions + 1},
		ValidationShape{...shape, class_fields: shape.class_fields + 1},
		ValidationShape{...shape, classes: shape.classes + 1},
		ValidationShape{...shape, handlers: shape.handlers + 1},
	] {
		assert !changed.matches(executable, 4)
	}
}

fn test_validation_cache_reuses_exact_stream_and_detects_instruction_mutation() {
	defer { diagnose_validation_cache_for_testing(false) }
	diagnose_validation_cache_for_testing(true)
	mut executable := validation_fixture()
	warm_validation(executable)!
	activity := diagnose_validation_cache_for_testing(false)
	assert activity.hits > 0 && activity.misses > 0
	executable.instructions[0].lhs = Operand.constant(1)
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Constant out of range')
	}
	executable.instructions[0].lhs = Operand.constant(0)
	executable.validate(0)!
	executable.instructions[0].dst = Operand.register(6)
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Register out of range')
	}
}

fn test_validation_rejects_invalid_opcode_after_a_cached_success() {
	mut executable := validation_fixture()
	warm_validation(executable)!
	for invalid in [-1, opcode_count] {
		executable.instructions[0].op = unsafe { OpCode(invalid) }
		if _ := executable.validate(0) {
			assert false, 'accepted opcode ${invalid}'
		} else {
			assert err.msg() == 'Invalid bytecode opcode'
		}
	}
}

fn test_validation_cache_checks_nested_operands_handlers_and_argument_count() {
	mut executable := validation_fixture()
	executable.instructions[0] = Instruction{ op: .call, dst: Operand.register(5), lhs: Operand.constant(0), rhs: Operand.constant(0), arguments: InstructionArguments{len: 1} }
	executable.argument_operands = [Operand.constant(0)]
	warm_validation(executable)!
	executable.argument_operands[0] = Operand.constant(1)
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Constant out of range')
	}
	executable.argument_operands[0] = Operand.constant(0)
	executable.validate(0)!
	executable.instructions[0].arguments = InstructionArguments{offset: 1, len: 1}
	if _ := executable.validate(0) { assert false } else { assert err.msg().contains('arguments out of range') }
	executable.instructions[0].arguments = InstructionArguments{len: 1}
	executable.validate(0)!
	executable.exception_handlers = [ExceptionHandlers{ start_offset: 0, end_offset: 1, handler_offset: 1, catches_exception: true }]
	executable.validate(0)!
	executable.validate(0)!
	executable.exception_handlers[0] = ExceptionHandlers{ start_offset: 0, end_offset: 3, handler_offset: 1, catches_exception: true }
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Invalid exception handler range')
	}
	executable.exception_handlers = []ExceptionHandlers{}
	executable.instructions[0] = Instruction{ op: .mov, dst: Operand.register(5), lhs: Operand.argument(0) }
	executable.validate(1)!
	executable.validate(1)!
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Argument out of range')
	}
}

fn test_validation_cache_checks_layout_and_identifier_table_lengths() {
	mut executable := validation_fixture()
	warm_validation(executable)!
	executable.constants = []Value{}
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Constant out of range')
	}
	executable.constants = [Value.from_i32(42)]
	executable.instructions[0] = Instruction{ op: .get_binding, dst: Operand.register(5), identifier: 0 }
	executable.identifier_table = [utf16_string('x')]
	executable.validate(0)!
	executable.validate(0)!
	executable.identifier_table = []Utf16String{}
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Identifier out of range')
	}
	executable.identifier_table = [utf16_string('x')]
	executable.registers_and_locals_count = 5
	if _ := executable.validate(0) {
		assert false
	} else {
		assert err.msg().contains('Register out of range')
	}
}

fn test_operand_bounds_keep_read_and_write_diagnostics() {
	mut executable := validation_fixture()
	executable.registers_and_locals_count = 8
	executable.local_index_base = 6
	executable.local_variable_names = [utf16_string('a'), utf16_string('b')]
	for operand in [Operand.register(7), Operand.local(1), Operand.constant(0), Operand.argument(1)] {
		executable.instructions[0] = Instruction{op: .mov, dst: Operand.local(1), lhs: operand}
		executable.validate(2)!
	}
	for operand in [Operand.register(8), Operand.local(2), Operand.constant(1), Operand.argument(2), Operand{}] {
		operand.slot(executable, 2, false) or {
			message := err.msg()
			// A bad input still takes precedence over a bad destination.
			executable.instructions[0] = Instruction{op: .mov, dst: Operand.constant(0), lhs: operand}
			if _ := executable.validate(2) { assert false } else { assert err.msg() == message }
			continue
		}
		assert false, 'expected an invalid input'
	}
	executable.instructions[0] = Instruction{op: .mov, dst: Operand.constant(0), lhs: Operand.argument(1)}
	if _ := executable.validate(2) {
		assert false
	} else {
		assert err.msg() == 'Cannot write to a constant operand'
	}
	executable.instructions[0].dst = Operand.argument(1)
	executable.validate(2)!
	executable.local_index_base++
	if _ := executable.validate(2) {
		assert false
	} else {
		assert err.msg() == 'Executable has an invalid local layout'
	}
}

fn test_common_instruction_targets_keep_operand_error_precedence() {
	mut executable := validation_fixture()
	executable.instructions[0] = Instruction{
		op: .jump_if_false
		target: executable.bytecode_length
		lhs: Operand.constant(1)
	}
	if _ := executable.validate(0) { assert false } else { assert err.msg() == 'Constant out of range' }
	executable.instructions[0].lhs = Operand.constant(0)
	if _ := executable.validate(0) { assert false } else { assert err.msg() == 'Jump target out of range' }
	executable.instructions[0].target = 1
	executable.validate(0)!

	executable.instructions[0] = Instruction{
		op: .get_binding
		identifier: 0
		dst: Operand.constant(0)
	}
	if _ := executable.validate(0) { assert false } else { assert err.msg() == 'Cannot write to a constant operand' }
	executable.instructions[0].dst = Operand.register(5)
	if _ := executable.validate(0) { assert false } else { assert err.msg() == 'Identifier out of range' }
	executable.identifier_table = [utf16_string('binding')]
	executable.validate(0)!
}

fn test_validation_snapshots_bound_extra_storage_for_large_executables() {
	count := validation_snapshot_limit / int(sizeof(Instruction)) + 1
	executable := &Executable{
		registers_and_locals_count: 5
		constants:                  [Value.from_i32(42)]
		bytecode_length:            u32(count)
		instructions:               []Instruction{len: count, init: Instruction{ op: .end, lhs: Operand.constant(0) }}
	}
	for _ in 0 .. 3 { executable.validate(0)! }
	assert executable.validation_snapshot == none
}
