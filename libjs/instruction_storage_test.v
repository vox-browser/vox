module libjs

$if gcboehm ? {
	fn C.GC_gcollect()
}

fn instruction_with_call_operands() Instruction {
	operands := []Operand{len: 64, init: Operand.register(u32(index))}
	return Instruction{op: .call, arguments: InstructionArguments.from_array(operands)}
}

fn test_instruction_retains_compact_operand_storage() {
	assert sizeof(InstructionArguments) <= sizeof(voidptr) + sizeof(int)
	assert sizeof(Instruction) <= 48
	assert Instruction{}.arguments.as_slice().len == 0
	instruction := instruction_with_call_operands()
	$if gcboehm ? { C.GC_gcollect() }
	view := instruction.arguments.as_slice()
	assert view.len == 64
	assert view.data == voidptr(instruction.arguments.data)
	for index, operand in view {
		assert operand.raw == Operand.register(u32(index)).raw
	}
}
