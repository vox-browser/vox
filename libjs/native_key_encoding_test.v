module libjs

import platform

fn test_native_key_encoding_preserves_word_order_endianness_and_existing_prefix() {
	defer { set_native_key_encoding_for_testing(true) }
	mut results := [][]u8{}
	words := [u32(0), 1, 255, 256, 0x12345678, 0xffffffff]!
	for enabled in [false, true] {
		set_native_key_encoding_for_testing(enabled)
		mut bytes := [u8(0xa5), 0x5a, 0xff]
		native_key_words(mut bytes, &words[0], words.len)
		native_key_u32(mut bytes, 0xff)
		results << bytes
	}
	assert results[0] == results[1]
	assert results[1] == [u8(0xa5), 0x5a, 0xff, 0, 0, 0, 0, 1, 0, 0, 0, 255, 0, 0, 0,
		0, 1, 0, 0, 0x78, 0x56, 0x34, 0x12, 255, 255, 255, 255, 255, 0, 0, 0]
}

fn test_in_place_native_key_encoding_does_not_allocate_a_word_array() {
	defer { set_native_key_encoding_for_testing(true) }
	set_native_key_encoding_for_testing(true)
	mut bytes := []u8{cap: 40000}
	before := platform.thread_arena_usage().used
	for value in 0 .. 10000 { native_key_u32(mut bytes, u32(value)) }
	assert bytes.len == 40000
	$if prealloc { assert platform.thread_arena_usage().used - before < 4096 }
	assert bytes[39996..] == [u8(15), 39, 0, 0]
}

fn test_native_instruction_key_rows_keep_relative_operands_and_unaligned_prefix() {
	defer { set_native_key_encoding_for_testing(true) }
	executable := &Executable{
		instructions: [
			Instruction{op: .call, lhs: Operand.local(0), identifier: 0x89abcdef,
				strict: true, arguments: InstructionArguments{offset: 1, len: 2}},
			Instruction{op: .call, lhs: Operand.local(1), target: 0x12345678,
				annex_b: true, arguments: InstructionArguments{offset: 2, len: 1}},
			Instruction{op: .end, lhs: Operand.register(6)},
		]
		argument_operands: [Operand.argument(50), Operand.constant(7), Operand.argument(9), Operand.local(28)]
	}
	mut expected := [u8(0xa5), 0x5a, 0xff]
	set_native_key_encoding_for_testing(false)
	for value in [
		u32(OpCode.call), 0xffffffff, Operand.local(0).raw, 0xffffffff, 0xffffffff,
		u32(0x89abcdef), 0, 1, 0, 2, Operand.constant(7).raw, Operand.argument(9).raw,
		u32(OpCode.call), 0xffffffff, Operand.local(1).raw, 0xffffffff, 0xffffffff,
		0, u32(0x12345678), 0, 1, 1, Operand.argument(9).raw,
		u32(OpCode.end), 0xffffffff, Operand.register(6).raw, 0xffffffff, 0xffffffff,
		0, 0, 0, 0, 0,
	] {
		native_key_u32(mut expected, value)
	}
	for enabled in [false, true] {
		set_native_key_encoding_for_testing(enabled)
		mut bytes := [u8(0xa5), 0x5a, 0xff]
		packed := append_native_instruction_keys(mut bytes, executable)
		$if little_endian {
			assert packed == (enabled && native_packed_key_rows && sizeof(Operand) == sizeof(u32))
		} $else {
			assert !packed
		}
		assert bytes == expected
	}
}
