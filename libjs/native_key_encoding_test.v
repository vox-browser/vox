module libjs

import crypto.sha256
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
		encoding := append_native_instruction_keys(mut bytes, executable)
		$if little_endian {
			assert (encoding != .scalar) == (enabled && native_packed_key_rows && sizeof(Operand) == sizeof(u32))
		} $else {
			assert encoding == .scalar
		}
		assert bytes == expected
	}
}

fn test_native_key_batch_preserves_unaligned_prefix_and_falls_back_for_shared_ranges() {
	$if little_endian {
		if !code_cache_has_bulk_instruction_layout() || sizeof(Operand) != sizeof(u32)
			|| __offsetof(Operand, raw) != 0 { return }
		executable := &Executable{
			instructions: [
				Instruction{op: .call, lhs: Operand.register(9), strict: true,
					arguments: InstructionArguments{offset: 1, len: 2}},
				Instruction{op: .call, lhs: Operand.register(10), annex_b: true,
					arguments: InstructionArguments{offset: 1, len: 2}},
				Instruction{op: .end},
			]
			argument_operands: [Operand.register(1), Operand.register(2), Operand.register(3)]
		}
		prefix := [u8(0xa5), 0x5a, 0xff]
		defer { set_native_key_encoding_for_testing(true) }
		set_native_key_encoding_for_testing(false)
		mut expected := prefix.clone()
		append_native_instruction_keys(mut expected, executable)
		set_native_key_encoding_for_testing(true)
		mut bytes := []u8{cap: expected.len - 1}
		bytes << prefix
		assert !try_append_native_key_batch(mut bytes, executable)
		assert bytes == prefix
		assert append_native_instruction_keys(mut bytes, executable) != .batched
		assert bytes == expected
		mut reserved := []u8{cap: expected.len}
		reserved << prefix
		assert try_append_native_key_batch(mut reserved, executable)
		assert reserved == expected
	}
}

fn test_disk_native_key_reserves_argument_space_and_can_grow_for_reused_ranges() {
	for reused in [false, true] {
		mut executable := &Executable{native_cache_scope: 'scope'}
		for index in 0 .. 32 {
			executable.instructions << Instruction{op: .call, arguments: InstructionArguments{
				offset: if reused { u32(0) } else { u32(index) }
				len: 1
			}}
			if !reused || index == 0 { executable.argument_operands << Operand.local(3) }
		}
		executable.bytecode_length = u32(executable.instructions.len)
		mut expected_bytes := []u8{}
		for value in [u32(0), 0, 0, 0, executable.bytecode_length] {
			native_key_u32(mut expected_bytes, value)
		}
		append_native_instruction_keys(mut expected_bytes, executable)
		expected := sha256.hexhash('abi:source:file:scope:' + sha256.sum(expected_bytes).hex())
		mut cache := NativeCodeCache{abi: 'abi'}
		assert cache.encoded_key_in_workspace('source', 'file', executable) == expected
		assert cache.stats.encoded_disk_keys == 1
		assert cache.stats.disk_keys_with_buffer_growth == u64(if reused || !reserve_native_key_operands { 1 } else { 0 })
	}
}
