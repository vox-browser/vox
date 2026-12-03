module libjs

import dl
import os
import strings

type NativeTableProbe = fn (u32) u32

fn test_native_word_literals_roundtrip_every_byte_and_the_zero_tail() {
	$if little_endian {
		directory := os.join_path(os.temp_dir(), 'vox-native-word-table-${os.getpid()}')
		os.mkdir(directory)!
		defer { os.rmdir_all(directory) or {} }
		source_path := os.join_path(directory, 'table.c')
		library_path := os.join_path(directory, 'table' + dl.dl_ext)
		mut words := []u32{cap: 65}
		for index in 0 .. 64 {
			byte := u32(index * 4)
			words << (byte | ((byte + 1) << 8) | ((byte + 2) << 16) | ((byte + 3) << 24))
		}
		words << u32(0x3f5c3022)
		mut source := strings.new_builder(2048)
		source.writeln('#include <stdint.h>')
		write_native_word_table(mut source, 'table', unsafe { &words[0] }, words.len, 1, true)
		source.writeln('uint32_t read_plan(uint32_t index){ return table.values[index]; }')
		os.write_file(source_path, source.str())!
		flags := $if macos { ['-dynamiclib'] } $else { ['-shared', '-fPIC'] }
		result := os.exec(['clang', '-std=c11', '-fno-strict-aliasing', '-O0', ...flags,
			source_path, '-o', library_path])
		assert result.exit_code == 0, result.output
		handle := dl.open_opt(library_path, dl.rtld_now | dl.rtld_local)!
		defer { dl.close(handle) }
		entry := unsafe { NativeTableProbe(dl.sym_opt(handle, 'read_plan')!) }
		for index, word in words {
			assert entry(u32(index)) == word
		}
		assert entry(u32(words.len)) == 0
	}
}

fn test_native_library_key_includes_binary_table_operands() {
	$if macos && arm64 {
		if !use_native_binary_tables || !use_native_word_literals() { return }
		directory := os.join_path(os.temp_dir(), 'vox-native "binary" café-${os.getpid()}')
		os.mkdir(directory)!
		defer { os.rmdir_all(directory) or {} }
		mut executable := &Executable{
			registers_and_locals_count: 7
			constants: [Value.from_i32(42), Value.from_i32(17)]
			instructions: [
				Instruction{op: .jump, target: 2},
				Instruction{op: .mov, lhs: Operand.constant(0), dst: Operand.register(5)},
				Instruction{op: .mov, lhs: Operand.constant(0), dst: Operand.register(5)},
				Instruction{op: .mov, lhs: Operand.register(5), dst: Operand.register(6)},
				Instruction{op: .end, lhs: Operand.register(6)},
			]
			bytecode_length: 5
		}
		first := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
		executable.instructions[2].lhs = Operand.constant(1)
		second := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
		assert first.stats.library != second.stats.library
		first_source := os.read_file(os.join_path(first.job, 'code.c'))!.all_before('__asm__(".section')
		second_source := os.read_file(os.join_path(second.job, 'code.c'))!.all_before('__asm__(".section')
		assert first_source == second_source
		assert os.read_bytes(os.join_path(first.job, native_table_file))! != os.read_bytes(os.join_path(second.job, native_table_file))!
		second.compile()!
		cached := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
		assert cached.stats.cache_hit && cached.job == ''
		loaded := cached.load(0)!
		dl.close(loaded.handle)
	}
}
