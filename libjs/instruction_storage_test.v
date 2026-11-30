module libjs

import strings

$if gcboehm ? {
	fn C.GC_gcollect()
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

fn test_compiler_output_survives_repeated_buffer_growth() {
	repetitions := 10000
	mut source := strings.new_builder(repetitions * 26 + 80)
	source.write_string('function add(a,b){return a+b}\nvar result=0;\n')
	for _ in 0 .. repetitions {
		source.write_string('result=add(result,2);\n')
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
	assert result.as_i32() == repetitions * 2
}
