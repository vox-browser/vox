module libjs

import math
import os

// Selected handlers from Interpreter/interpreter.flap. Environment operations
// currently use the frame's lexical environment rather than an environment cell
// operand. Branch targets and source maps are instruction indices in this port.
pub enum OpCode {
	mov
	add
	sub
	mul
	div
	mod_
	exp
	strict_equals
	strict_inequals
	loose_equals
	loose_inequals
	less_than
	less_than_equals
	greater_than
	greater_than_equals
	in_op
	instance_of
	bitwise_and
	bitwise_or
	bitwise_xor
	left_shift
	right_shift
	unsigned_right_shift
	unary_plus
	unary_minus
	bitwise_not
	not_op
	typeof_op
	to_numeric
	increment
	decrement
	get_binding
	get_callee_and_this
	get_property
	put_property
	delete_property
	delete_binding
	call
	construct
	new_function
	new_function_with_name
	new_object
	new_array
	new_regexp
	define_property
	set_object_literal_prototype
	require_object_coercible
	to_property_key
	copy_object_excluding_keys
	typeof_binding
	set_binding
	set_variable
	initialize_binding
	create_mutable_binding
	create_immutable_binding
	enter_scope
	leave_scope
	resolve_this_binding
	get_import_meta
	jump
	jump_if_true
	jump_if_false
	jump_if_nullish
	end
	throw_op
	catch_op
	get_object_property_iterator
	property_name_iterator_next
	get_sync_iterator
	sync_iterator_next
	close_sync_iterator
	close_sync_iterator_throw
	sync_iterator_step_value
	sync_iterator_elide
	sync_iterator_to_array
	new_class
	new_class_method
	define_class_method
	get_argument
	get_rest_arguments
	enter_function_body
	get_new_target
	get_super_constructor
	super_construct
	record_empty_class_field
	initialize_empty_static_fields
	to_string
	new_class_field_initializer
	enter_class_private_environment
	record_private_class_method
	get_private
	put_private
	has_private
	copy_data_properties
	super_construct_with_array
	await_value
	resume_async
	get_template_object
	call_with_array
	construct_with_array
	resolve_super_reference
	get_super_property
	put_super_property
	delete_super_property
	get_super_this
	record_class_static_block
	get_binding_reference
	put_binding_reference
	import_call
	generator_start
	yield_value
	get_generator_resume_kind
	get_generator_resume_value
	yield_iterator_result
	generator_delegate_step
	nop
	enter_object_scope
	read_binding_reference
	get_async_iterator
	async_delegate_call
	async_delegate_result
}

const opcode_count = int(OpCode.async_delegate_result) + 1

// An instruction's operand list: a range of its executable's
// `argument_operands`. Instructions hold no pointers, so compiled code can run
// straight from a mapped code-cache file. Most have no additional operands.
pub struct InstructionArguments {
	offset u32
	len    u32
}

// Borrow a read-only view for validation, serialization or execution; it is
// valid while the executable retains its operands. validate() checked the range.
@[inline]
pub fn (executable &Executable) arguments_of(arguments InstructionArguments) []Operand {
	return array{
		data:         unsafe { &Operand(executable.argument_operands.data) + arguments.offset }
		len:          int(arguments.len)
		cap:          int(arguments.len)
		element_size: int(sizeof(Operand))
	}
}

pub struct Instruction {
pub mut:
	op         OpCode
	dst        Operand
	lhs        Operand
	rhs        Operand
	src        Operand
	identifier u32
	target     u32
	strict     bool
	annex_b    bool
	arguments  InstructionArguments
}

pub struct GlobalBinding {
pub:
	name        Utf16String
	is_lexical  bool
	is_constant bool
	is_annex_b  bool
}

fn (instruction Instruction) input_count() int {
	return match instruction.op {
		.add, .sub, .mul, .div, .mod_, .exp, .strict_equals, .strict_inequals, .loose_equals,
		.loose_inequals, .less_than, .less_than_equals, .greater_than, .greater_than_equals,
		.bitwise_and, .bitwise_or, .bitwise_xor, .left_shift, .right_shift, .unsigned_right_shift,
		.in_op, .instance_of, .call, .put_binding_reference, .import_call {
			2
		}
		.get_property, .get_private, .has_private, .delete_property, .get_super_property, .delete_super_property, .record_class_static_block, .new_regexp, .set_object_literal_prototype, .close_sync_iterator_throw, .new_class_method, .copy_data_properties, .super_construct_with_array, .async_delegate_result {
			2
		}
		.put_property, .put_private, .put_super_property, .record_private_class_method, .define_property, .define_class_method, .new_class, .record_empty_class_field, .call_with_array, .construct_with_array, .generator_delegate_step, .async_delegate_call {
			3
		}
		.mov, .unary_plus, .unary_minus, .bitwise_not, .not_op, .typeof_op, .to_numeric, .to_string,
		.increment, .decrement, .set_binding, .set_variable, .initialize_binding, .jump_if_true,
		.require_object_coercible, .to_property_key, .copy_object_excluding_keys,
		.initialize_empty_static_fields,
		.new_class_field_initializer,
		.get_super_this, .resolve_super_reference, .enter_object_scope, .read_binding_reference,
		.get_object_property_iterator, .property_name_iterator_next,
		.get_sync_iterator, .get_async_iterator, .sync_iterator_next, .close_sync_iterator,
		.sync_iterator_step_value, .sync_iterator_elide, .sync_iterator_to_array,
		.jump_if_false, .jump_if_nullish, .end, .throw_op, .construct, .super_construct, .new_array, .new_function_with_name, .await_value, .yield_value, .yield_iterator_result {
			1
		}
		else {
			0
		}
	}
}

// input_count() and writes_operand() per opcode, computed once from those
// definitions: the dispatch loop asks both for every instruction, and each is
// a long match over the opcode.
struct OpcodeOperandFacts {
	input_counts []u8
	writes       []bool
	validation   []u16
}

const opcode_operand_facts = compute_opcode_operand_facts()
const opcode_validation_input_mask = u16(3)
const opcode_check_destination = u16(1) << 2
const opcode_check_secondary_destination = u16(1) << 3
const opcode_check_field_initializer = u16(1) << 4
const opcode_check_arguments = u16(1) << 5
const opcode_check_function = u16(1) << 6
const opcode_check_identifier = u16(1) << 7
const opcode_check_jump = u16(1) << 8
const opcode_check_class_metadata = u16(1) << 9
const opcode_check_binding_reference = u16(1) << 10
const validate_packed_opcode_facts = os.getenv('VOX_LIBJS_VALIDATE_PACKED_OPCODE_FACTS') != '0'
const validate_common_instruction_rows = os.getenv('VOX_LIBJS_VALIDATE_COMMON_INSTRUCTION_ROWS') != '0'

fn (op OpCode) validation_flags() u16 {
	return match op {
		.call, .construct, .super_construct, .copy_object_excluding_keys, .enter_class_private_environment {
			opcode_check_arguments
		}
		.new_function, .new_function_with_name, .new_class_method { opcode_check_function }
		.get_binding, .typeof_binding, .delete_binding,
		.set_binding, .set_variable, .initialize_binding, .create_mutable_binding, .create_immutable_binding {
			opcode_check_identifier
		}
		.get_callee_and_this { opcode_check_identifier | opcode_check_secondary_destination }
		.get_binding_reference { opcode_check_identifier | opcode_check_binding_reference }
		.put_binding_reference { opcode_check_binding_reference }
		.new_class_field_initializer { opcode_check_field_initializer }
		.new_class, .define_class_method, .record_empty_class_field, .record_private_class_method {
			opcode_check_class_metadata
		}
		.jump, .jump_if_true, .jump_if_false, .jump_if_nullish, .property_name_iterator_next,
		.sync_iterator_next {
			opcode_check_jump
		}
		else { u16(0) }
	}
}

fn compute_opcode_operand_facts() OpcodeOperandFacts {
	mut input_counts := []u8{len: opcode_count}
	mut writes := []bool{len: opcode_count}
	mut validation := []u16{len: opcode_count}
	for index in 0 .. opcode_count {
		instruction := Instruction{
			op: unsafe { OpCode(index) }
		}
		input_count := u8(instruction.input_count())
		writes_operand := instruction.writes_operand()
		input_counts[index] = input_count
		writes[index] = writes_operand
		validation[index] = instruction.op.validation_flags() | u16(input_count) |
			(if writes_operand { opcode_check_destination } else { u16(0) })
	}
	return OpcodeOperandFacts{
		input_counts: input_counts
		writes:       writes
		validation:   validation
	}
}

@[inline]
fn (instruction &Instruction) dispatch_input_count() int {
	return int(unsafe { opcode_operand_facts.input_counts[int(instruction.op)] })
}

@[inline]
fn (instruction &Instruction) dispatch_writes_operand() bool {
	return unsafe { opcode_operand_facts.writes[int(instruction.op)] }
}

@[inline]
fn (instruction &Instruction) input_operand(index int) Operand {
	return match index {
		0 { instruction.lhs }
		1 { instruction.rhs }
		else { instruction.src }
	}
}

fn (instruction Instruction) writes_operand() bool {
	return instruction.op !in [.nop, .put_property, .put_super_property, .put_binding_reference, .define_property, .define_class_method, .set_binding, .set_variable, .initialize_binding,
		.put_private, .record_private_class_method, .enter_class_private_environment,
		.create_mutable_binding, .create_immutable_binding, .enter_scope, .enter_object_scope, .leave_scope, .enter_function_body, .jump,
		.require_object_coercible, .set_object_literal_prototype, .copy_data_properties,
		.record_empty_class_field, .record_class_static_block, .initialize_empty_static_fields,
		.close_sync_iterator, .close_sync_iterator_throw,
		.sync_iterator_elide, .await_value, .yield_value, .yield_iterator_result, .generator_start,
		.jump_if_true, .jump_if_false, .jump_if_nullish, .end, .throw_op]
}

const validate_operands_with_slots = os.getenv('VOX_LIBJS_VALIDATE_OPERANDS_WITH_SLOTS') == '1'
const validate_encoded_operand_limits = os.getenv('VOX_LIBJS_VALIDATE_ENCODED_OPERAND_LIMITS') != '0'

@[inline]
fn operand_fits_validation_bounds(operand Operand, bounds &u32, writing bool) bool {
	if validate_operands_with_slots { return false }
	tag := operand.raw >> 29
	return tag <= u32(OperandType.argument) && (!writing || tag != u32(OperandType.constant))
		&& operand.index() < unsafe { bounds[tag] }
}

// Limit each valid tag to the operand index it can encode. A separate write
// limit for constants and zero limits for invalid tags reject all such values.
fn encoded_operand_validation_limits(registers u32, locals u32, constants u32, arguments u32) [8]u32 {
	index_count := u32(1) << 29
	return [math.min(registers, index_count), index_count + math.min(locals, index_count),
		2 * index_count + math.min(constants, index_count), 3 * index_count + math.min(arguments, index_count),
		u32(0), 0, 0, 0]!
}

@[inline]
fn operand_fits_validation_limits(operand Operand, limits &u32) bool {
	return operand.raw < unsafe { limits[operand.raw >> 29] }
}

pub fn (executable &Executable) validate(arguments_count u32) ! {
	if executable.reuse_validation(arguments_count) { return }
	if executable.instructions.len == 0
		|| executable.bytecode_length != u32(executable.instructions.len) {
		return error('Executable has no valid instruction stream')
	}
	if executable.registers_and_locals_count < reserved_register_count {
		return error('Executable is missing reserved registers')
	}
	if u64(executable.registers_and_locals_count) + u64(executable.constants.len) + arguments_count > 0xffffffff {
		return error('Executable value layout overflows u32')
	}
	if executable.local_variable_names.len > 0
		&& (executable.local_index_base < reserved_register_count
		|| u64(executable.local_index_base) + u64(executable.local_variable_names.len) > executable.registers_and_locals_count) {
		return error('Executable has an invalid local layout')
	}
	if validate_packed_opcode_facts && validate_common_instruction_rows
		&& validate_encoded_operand_limits && !validate_operands_with_slots {
		executable.validate_instruction_stream[CommonOpcodeValidation](arguments_count)!
	} else if validate_packed_opcode_facts {
		executable.validate_instruction_stream[PackedOpcodeValidation](arguments_count)!
	} else {
		executable.validate_instruction_stream[SeparateOpcodeValidation](arguments_count)!
	}
	mut previous_end := u32(0)
	for handler in executable.exception_handlers {
		if handler.start_offset < previous_end || handler.start_offset >= handler.end_offset
			|| handler.end_offset > executable.bytecode_length
			|| handler.handler_offset >= executable.bytecode_length {
			return error('Invalid exception handler range')
		}
		previous_end = handler.end_offset
	}
	executable.remember_validation(arguments_count)
}

struct PackedOpcodeValidation {}
struct SeparateOpcodeValidation {}
struct CommonOpcodeValidation {}

// Specialize the loop once per validation policy. Keep the scalar form as a
// same-executable benchmark control without a policy branch on every row.
fn (executable &Executable) validate_instruction_stream[P](arguments_count u32) ! {
	// The frame layout is already checked. Valid operands only need a tag
	// and index check here. Use the checked slot resolver on failure so
	// invalid bytecode keeps the same error and validation order.
	bounds := [executable.registers_and_locals_count, u32(executable.local_variable_names.len),
		u32(executable.constants.len), arguments_count]!
	use_encoded_limits := $if P is CommonOpcodeValidation { true } $else {
		validate_encoded_operand_limits && !validate_operands_with_slots
	}
	mut read_limits := [8]u32{}
	mut write_limits := [8]u32{}
	if use_encoded_limits {
		read_limits = encoded_operand_validation_limits(bounds[0], bounds[1], bounds[2], bounds[3])
		write_limits = read_limits
		write_limits[u32(OperandType.constant)] = 0
	}
	facts := unsafe { &u16(opcode_operand_facts.validation.data) }
	for index in 0 .. executable.instructions.len {
		instruction := unsafe { &Instruction(executable.instructions.data) + index }
		opcode := int(instruction.op)
		if opcode < 0 || opcode >= opcode_count { return error('Invalid bytecode opcode') }
		if u64(instruction.arguments.offset) + u64(instruction.arguments.len) > u64(executable.argument_operands.len) {
			return error('Instruction arguments out of range')
		}
		checks := unsafe { facts[opcode] }
		field_initializer := $if P is SeparateOpcodeValidation {
			instruction.op == .new_class_field_initializer
		} $else {
			checks & opcode_check_field_initializer != 0
		}
		if field_initializer && instruction.identifier >= u32(executable.class_field_initializers.len) {
			return error('Class field initializer index out of range')
		}
		input_count := $if P is SeparateOpcodeValidation {
			instruction.dispatch_input_count()
		} $else {
			int(checks & opcode_validation_input_mask)
		}
		if use_encoded_limits {
			if input_count >= 1 && !operand_fits_validation_limits(instruction.lhs, &read_limits[0]) {
				instruction.lhs.slot(executable, arguments_count, false)!
			}
			if input_count >= 2 && !operand_fits_validation_limits(instruction.rhs, &read_limits[0]) {
				instruction.rhs.slot(executable, arguments_count, false)!
			}
			if input_count >= 3 && !operand_fits_validation_limits(instruction.src, &read_limits[0]) {
				instruction.src.slot(executable, arguments_count, false)!
			}
		} else {
			for input_index in 0 .. input_count {
				operand := instruction.input_operand(input_index)
				if !operand_fits_validation_bounds(operand, &bounds[0], false) {
					operand.slot(executable, arguments_count, false)!
				}
			}
		}
		writes_destination := $if P is SeparateOpcodeValidation {
			instruction.dispatch_writes_operand()
		} $else {
			checks & opcode_check_destination != 0
		}
		if writes_destination
			&& !(if use_encoded_limits { operand_fits_validation_limits(instruction.dst, &write_limits[0]) }
				else { operand_fits_validation_bounds(instruction.dst, &bounds[0], true) }) {
			instruction.dst.slot(executable, arguments_count, true)!
		}
		$if P is CommonOpcodeValidation {
			// Fixed operands are valid. Most rows have no other checks,
			// or carry only an identifier or jump target.
			remaining := checks & ~(opcode_validation_input_mask | opcode_check_destination)
			if remaining == 0 { continue }
			if remaining == opcode_check_identifier {
				if instruction.identifier >= u32(executable.identifier_table.len) {
					return error('Identifier out of range')
				}
				continue
			}
			if remaining == opcode_check_jump {
				if instruction.target >= executable.bytecode_length {
					return error('Jump target out of range')
				}
				continue
			}
		}
		writes_secondary := $if P is SeparateOpcodeValidation {
			instruction.op == .get_callee_and_this
		} $else {
			checks & opcode_check_secondary_destination != 0
		}
		if writes_secondary
			&& !(if use_encoded_limits { operand_fits_validation_limits(instruction.rhs, &write_limits[0]) }
				else { operand_fits_validation_bounds(instruction.rhs, &bounds[0], true) }) {
			instruction.rhs.slot(executable, arguments_count, true)!
		}
		if checks & opcode_check_arguments != 0 {
			for argument in executable.arguments_of(instruction.arguments) {
				if !(if use_encoded_limits { operand_fits_validation_limits(argument, &read_limits[0]) }
					else { operand_fits_validation_bounds(argument, &bounds[0], false) }) {
					argument.slot(executable, arguments_count, false)!
				}
			}
		}
		if checks & opcode_check_function != 0 && (executable.parsed_source == unsafe { nil }
			|| instruction.identifier >= u32(executable.parsed_source.function_table.entries.len)) {
			return error('Function index out of range')
		}
		has_class_metadata := $if P is SeparateOpcodeValidation { true } $else {
			checks & opcode_check_class_metadata != 0
		}
		if has_class_metadata {
			if instruction.op == .new_class && instruction.identifier >= u32(executable.class_source_spans.len) { return error('Class source index out of range') }
			if instruction.op == .define_class_method && instruction.identifier > 2 { return error('Invalid class method kind') }
			if instruction.op == .record_empty_class_field && instruction.identifier > 1 { return error('Invalid class field kind') }
			if instruction.op == .record_private_class_method && (instruction.identifier > 2 || instruction.target > 1) { return error('Invalid private class method kind') }
		}
		mut global_reference_write := false
		check_binding_reference := $if P is SeparateOpcodeValidation { true } $else {
			checks & opcode_check_binding_reference != 0
		}
		if check_binding_reference {
			global_reference_write = instruction.op == .put_binding_reference && instruction.target == global_binding_scope
			if (global_reference_write || (instruction.op == .get_binding_reference && instruction.target == global_binding_scope)) && !instruction.strict {
				return error('Global binding reference requires strict mode')
			}
		}
		if (global_reference_write || checks & opcode_check_identifier != 0)
			&& instruction.identifier >= u32(executable.identifier_table.len) {
			return error('Identifier out of range')
		}
		if checks & opcode_check_jump != 0 && instruction.target >= executable.bytecode_length {
			return error('Jump target out of range')
		}
	}
}
