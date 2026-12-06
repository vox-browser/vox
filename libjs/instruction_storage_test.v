module libjs

import strings
import os
import platform

$if gcboehm ? {
	fn C.GC_gcollect()
}

$if vox_js_heap ? {
	#include <gc/gc_inline.h>
	#include <gc/gc_mark.h>
	fn C.GC_base(pointer voidptr) voidptr
	fn C.GC_get_kind_and_size(pointer voidptr, size voidptr) i32
	const C.GC_I_PTRFREE i32
}

fn executable_with_call_operands() &Executable {
	operands := []Operand{len: 64, init: Operand.register(u32(index))}
	return &Executable{
		instructions: [Instruction{op: .call, arguments: InstructionArguments{len: 64}}]
		argument_operands: operands
	}
}

fn test_instruction_holds_no_pointers() {
	// A code-cache file maps instructions into every process that runs them.
	assert sizeof(InstructionArguments) == 8
	assert sizeof(Instruction) == 40
	assert sizeof(BytecodeSourcePosition) == 16 && sizeof(OperandSlots) == 8 && sizeof(Operand) == 4
	assert Executable{}.arguments_of(InstructionArguments{}).len == 0
	executable := executable_with_call_operands()
	$if gcboehm ? { C.GC_gcollect() }
	view := executable.arguments_of(executable.instructions[0].arguments)
	assert view.len == 64
	assert view.data == voidptr(executable.argument_operands.data)
	for index, operand in view {
		assert operand.raw == Operand.register(u32(index)).raw
	}
}

fn test_compiler_identifier_table_reuses_exact_names_across_growth() {
	mut generator := BytecodeGenerator{executable: &Executable{}}
	names := ['name', 'same', 'κλ', 'κμ', 'x', 'xyz']
	for index, name in names {
		assert generator.identifier(utf16_string(name)) == u32(index)
	}
	for index in names.len .. 80 {
		assert generator.identifier(utf16_string('identifier${index}')) == u32(index)
		assert generator.identifier(utf16_string('κμ')) == 3
		assert generator.identifier(utf16_string('name')) == 0
	}
	for index in names.len .. 80 {
		assert generator.identifier(utf16_string('identifier${index}')) == u32(index)
	}
	mut units := [u16(0xd800)]
	assert generator.identifier(Utf16String.from_units(units)) == 80
	units[0] = 0xd801
	assert generator.identifier(Utf16String.from_units(units)) == 81
	assert generator.identifier(Utf16String.from_units([u16(0xd800)])) == 80
	assert generator.executable.identifier_table.len == 82
}

fn test_compiler_output_reservation_does_not_publish_unused_slots() {
	mut generator := BytecodeGenerator{
		executable: &Executable{registers_and_locals_count: reserved_register_count}
	}
	reserved := generator.begin_compiler_output()
	defer { generator.output_storage.finish() }
	$if prealloc {
		assert reserved == (reserve_compiler_output_buffers && !keep_compiler_output_buffers)
	}
	if reserved {
		assert generator.executable.instructions.cap > 0
		assert generator.executable.constants.cap > 0
		assert generator.executable.bytecode_source_positions.cap > 0
		assert generator.executable.argument_operands.cap == 0
	}
	generator.emit(Instruction{op: .end, lhs: Operand.register(register_accumulator)})
	generator.publish_compiler_output()
	body := generator.executable
	assert body.instructions.len == 1 && body.instructions[0].op == .end
	assert body.constants.len == 0 && body.argument_operands.len == 0
	assert body.bytecode_source_positions.len == 1
	$if prealloc {
		if !keep_compiler_output_buffers {
			assert body.instructions.cap == 1
			assert body.constants.cap == 0
			assert body.bytecode_source_positions.cap == 1
		}
	}
}

fn test_compiler_output_reservations_grow_independently() {
	mut generator := BytecodeGenerator{
		executable: &Executable{registers_and_locals_count: reserved_register_count}
	}
	generator.begin_compiler_output()
	defer { generator.output_storage.finish() }
	generator.constant(Value.from_i32(41))
	generator.range.start = Position{line: 7}
	for index in 0 .. initial_instruction_capacity + 1 {
		generator.emit(Instruction{op: .mov, dst: Operand.register(u32(index + 1)),
			lhs: Operand.constant(0), strict: index % 2 == 0})
	}
	for index in 0 .. initial_constant_capacity {
		generator.constant(Value.from_i32(i32(index)))
	}
	for index in 0 .. initial_source_position_capacity {
		generator.range.start = Position{line: u32(index + 10)}
		generator.emit(Instruction{op: .nop})
	}
	generator.publish_compiler_output()
	body := generator.executable
	assert body.instructions.len == initial_instruction_capacity + 1 + initial_source_position_capacity
	for index in 0 .. initial_instruction_capacity + 1 {
		instruction := body.instructions[index]
		assert instruction.op == .mov && instruction.dst == Operand.register(u32(index + 1))
		assert instruction.lhs == Operand.constant(0) && instruction.strict == (index % 2 == 0)
	}
	assert body.instructions.last().op == .nop
	assert body.constants.len == initial_constant_capacity + 1
	assert body.constants.first().as_i32() == 41
	assert body.constants.last().as_i32() == initial_constant_capacity - 1
	assert body.bytecode_source_positions.len == initial_source_position_capacity + 1
	assert body.bytecode_source_positions.first().start.line == 7
	assert body.bytecode_source_positions.last().start.line == initial_source_position_capacity + 9
}

fn test_compiler_output_survives_repeated_buffer_growth() {
	repetitions := 10000
	mut source := strings.new_builder(repetitions * 26 + 80)
	source.write_string('function add(a,b){return a+b}\nvar result=0;\n')
	for index in 0 .. repetitions {
		// Distinct immediates still grow the constant table when enabled
		// operand reuse deduplicates repeated values.
		source.write_string('result=add(result,${index});\n')
	}
	source.write_string('result')

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source.str(), vm.realm(), 'grown-bytecode.js', unsafe { nil })!
	executable := script.compile(mut vm)!
	assert executable.instructions.len * int(sizeof(Instruction)) > 65536
	assert executable.constants.len * int(sizeof(Value)) > 65536
	assert executable.bytecode_source_positions.len * int(sizeof(BytecodeSourcePosition)) > 65536
	$if prealloc {
		if !keep_compiler_output_buffers {
			assert executable.instructions.cap == executable.instructions.len
			assert executable.constants.cap == executable.constants.len
			assert executable.bytecode_source_positions.cap == executable.bytecode_source_positions.len
		}
	}
	// A second compilation may reuse the first compilation's scratch blocks.
	mut second := Script.parse('var value=0; value+=1; value', vm.realm(), 'second.js', unsafe { nil })!
	second.compile(mut vm)!
	first := executable.source_range_at(0)?
	last := executable.source_range_at(u32(executable.instructions.len - 1))?
	assert first.filename().str() == 'grown-bytecode.js'
	assert last.filename().str() == first.filename().str()
	// The generated epilogue uses the whole program's source range.
	final_source_line := u32(repetitions + 3)
	assert executable.bytecode_source_positions.any(it.start.line == final_source_line)
	result := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 500000})!
	assert result.as_i32() == repetitions * (repetitions - 1) / 2
}

fn test_published_integer_records_are_atomic_and_values_are_scanned() {
	$if vox_js_heap ? {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		heap := platform.js_heap_enter()
		assert heap != 0
		mut script := Script.parse('function echo(a) { return a } echo("alive")', vm.realm(), 'gc-bytecode.js', unsafe { nil })!
		executable := script.compile(mut vm)!
		slots := executable.compute_operand_slots(executable.operand_bases())
		reader := CodeReader{bytes: unsafe { borrow_bytecode_test_bytes(executable.instructions) }}
		copied := reader.bytecode_records_at[Instruction](0, executable.instructions.len)
		platform.js_heap_leave(heap)
		platform.js_heap_collect()
		if !keep_compiler_output_buffers {
			pointer_free := !scan_bytecode_records && os.getenv('VOX_JS_HEAP_SCAN_NOSCAN') != '1'
			assert executable.argument_operands.len > 0
			for pointer in [executable.instructions.data, executable.argument_operands.data,
				executable.bytecode_source_positions.data, slots.data, copied.data] {
				assert platform.js_heap_owns(pointer)
				assert (C.GC_get_kind_and_size(pointer, unsafe { nil }) == C.GC_I_PTRFREE) == pointer_free
			}
			if group_compiler_output_buffers && !scan_bytecode_records {
				assert C.GC_base(executable.bytecode_source_positions.data) == executable.instructions.data
				assert C.GC_base(executable.argument_operands.data) == executable.instructions.data
			}
		}
		assert C.GC_get_kind_and_size(executable.constants.data, unsafe { nil }) != C.GC_I_PTRFREE
		assert copied.data != executable.instructions.data
		assert copied == executable.instructions
		assert slots[0] == instruction_operand_slots(&copied[0], executable.operand_bases(), executable.argument_operands)
		assert vm.run(mut script)!.as_string().str() == 'alive'
	}
}

@[unsafe]
fn borrow_bytecode_test_bytes(instructions []Instruction) []u8 {
	size := instructions.len * int(sizeof(Instruction))
	return array{data: instructions.data, len: size, cap: size, element_size: 1}
}
