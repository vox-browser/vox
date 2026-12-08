module libjs

struct OperandSlotFailure {
	operand Operand
	writing bool
	message string
}

fn test_operand_slot_preserves_offsets_and_validation() {
	mut executable := &Executable{
		registers_and_locals_count: 7
		local_index_base:           5
		local_variable_names:       [utf16_string('a'), utf16_string('b')]
		constants:                  [Value.from_i32(41), Value.from_i32(42)]
	}
	assert Operand.register(6).slot(executable, 2, true)! == 6
	assert Operand.local(1).slot(executable, 2, true)! == 6
	assert Operand.constant(1).slot(executable, 2, false)! == 8
	assert Operand.argument(1).slot(executable, 2, true)! == 10
	for invalid in [
		OperandSlotFailure{Operand.register(7), false, 'Register out of range'},
		OperandSlotFailure{Operand.local(2), false, 'Local out of range'},
		OperandSlotFailure{Operand.constant(1), true, 'Cannot write to a constant operand'},
		OperandSlotFailure{Operand.constant(2), false, 'Constant out of range'},
		OperandSlotFailure{Operand.argument(2), false, 'Argument out of range'},
		OperandSlotFailure{Operand{ raw: u32(4) << 29 }, false, 'Invalid bytecode operand 2147483648'},
		OperandSlotFailure{Operand{}, false, 'Invalid bytecode operand 4294967295'},
	] {
		if _ := invalid.operand.slot(executable, 2, invalid.writing) {
			assert false, 'Expected ${invalid.message}'
		} else {
			assert err.msg() == invalid.message
		}
	}
	executable.local_index_base = 6
	if _ := Operand.local(1).slot(executable, 2, true) {
		assert false, 'Expected a local whose mapped slot exceeds the frame to fail'
	} else {
		assert err.msg() == 'Local out of range'
	}
}

// The dispatch loop resolves operands of a validated executable without the
// checks: every valid operand of each kind maps to the same frame slot.
fn test_validated_operand_slots_match_checked_slots() {
	executable := &Executable{
		registers_and_locals_count: 7
		local_index_base:           5
		local_variable_names:       [utf16_string('a'), utf16_string('b')]
		constants:                  [Value.from_i32(41), Value.from_i32(42)]
	}
	mut operands := []Operand{}
	for index in u32(0) .. 7 { operands << Operand.register(index) }
	for index in u32(0) .. 2 {
		operands << Operand.local(index)
		operands << Operand.constant(index)
	}
	for index in u32(0) .. 3 { operands << Operand.argument(index) }
	for operand in operands {
		assert operand.validated_slot(executable) == operand.slot(executable, 3, false)!
	}
}

fn test_native_operand_slots_match_checked_values_and_errors() {
	for registers in [u32(7), u32(0xffffffff)] {
		executable := &Executable{
			registers_and_locals_count: registers
			local_index_base:           6
			local_variable_names:       [utf16_string('a'), utf16_string('b')]
			constants:                  [Value.from_i32(41), Value.from_i32(42)]
		}
		for operand in [
			Operand.register(6), Operand.register(7), Operand.register(0x1fffffff),
			Operand.local(0), Operand.local(1), Operand.local(2),
			Operand.constant(0), Operand.constant(1), Operand.constant(2),
			Operand.argument(0), Operand{raw: u32(4) << 29}, Operand{},
		] {
			if expected := operand.slot(executable, 0, false) {
				assert native_slot(operand, executable)! == expected
			} else {
				message := err.msg()
				if _ := native_slot(operand, executable) {
					assert false, 'Expected ${message}'
				} else {
					assert err.msg() == message
				}
			}
		}
	}
}

// The dispatch loop's per-opcode tables agree with the definitions for every
// opcode in declaration order.
fn test_opcode_operand_tables_match_instruction_definitions() {
	assert opcode_operand_facts.input_counts.len == opcode_count
	for index in 0 .. opcode_count {
		instruction := Instruction{
			op: unsafe { OpCode(index) }
		}
		assert instruction.dispatch_input_count() == instruction.input_count()
		assert instruction.dispatch_writes_operand() == instruction.writes_operand()
		checks := opcode_operand_facts.validation[index]
		assert int(checks & opcode_validation_input_mask) == instruction.input_count()
		assert (checks & opcode_check_destination != 0) == instruction.writes_operand()
	}
}

fn test_global_reference_checks_strict_mode_before_identifier_bounds() {
	for op in [OpCode.get_binding_reference, .put_binding_reference] {
		mut executable := &Executable{
			registers_and_locals_count: reserved_register_count
			bytecode_length: 1
			instructions: [Instruction{op: op, target: global_binding_scope,
				dst: Operand.register(0), lhs: Operand.register(0), rhs: Operand.register(0)}]
		}
		if _ := executable.validate(0) {
			assert false, 'a global reference requires strict code'
		} else {
			assert err.msg() == 'Global binding reference requires strict mode'
		}
		executable.instructions[0].strict = true
		if _ := executable.validate(0) {
			assert false, 'the global name is outside the identifier table'
		} else {
			assert err.msg() == 'Identifier out of range'
		}
		executable.identifier_table = [utf16_string('value')]
		executable.validate(0)!
	}
}

fn test_encoded_operand_limits_reject_empty_and_invalid_tags() {
	limits := encoded_operand_validation_limits(8, 0, 1, 0x20000001)
	assert operand_fits_validation_limits(Operand.register(7), &limits[0])
	assert !operand_fits_validation_limits(Operand.register(8), &limits[0])
	assert !operand_fits_validation_limits(Operand.local(0), &limits[0])
	assert operand_fits_validation_limits(Operand.constant(0), &limits[0])
	assert !operand_fits_validation_limits(Operand.constant(1), &limits[0])
	assert operand_fits_validation_limits(Operand.argument(0x1fffffff), &limits[0])
	assert !operand_fits_validation_limits(Operand{raw: u32(4) << 29}, &limits[0])
	assert !operand_fits_validation_limits(Operand{}, &limits[0])
}

fn test_executable_validates_sources_before_destination() {
	mut executable := &Executable{
		registers_and_locals_count: reserved_register_count + 2
		bytecode_length: 1
		instructions: [Instruction{op: .add, dst: Operand.constant(0), lhs: Operand.argument(0),
			rhs: Operand.register(0)}]
	}
	if _ := executable.validate(0) {
		assert false, 'The first instruction has no argument slot'
	} else {
		assert err.msg() == 'Argument out of range'
	}
	if _ := executable.validate(1) {
		assert false, 'The destination cannot be a constant'
	} else {
		assert err.msg() == 'Cannot write to a constant operand'
	}
	executable.instructions[0].dst = Operand.register(0)
	executable.validate(1)!
}
