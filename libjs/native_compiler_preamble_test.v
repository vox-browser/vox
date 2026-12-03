module libjs

import dl
import os

fn unexpected_preamble_bytecode(_ voidptr, pc u32) u32 {
	panic('Unexpected interpreter step at ${pc}')
}

fn test_native_compiler_reuses_and_recovers_precompiled_header() {
	$if macos && arm64 {
		if !native_compiler_preamble_enabled { return }
		tmp := os.getenv_opt('TMPDIR') or { os.temp_dir() }
		directory := os.join_path(tmp, 'vox-native-preamble-${os.getpid()}')
		os.mkdir(directory)!
		defer { os.rmdir_all(directory) or {} }
		mut executable := &Executable{
			registers_and_locals_count: 6
			constants: [Value.from_i32(42), Value.from_i32(17), Value.from_i32(29), Value.from_i32(37)]
			instructions: [
				Instruction{op: .mov, lhs: Operand.constant(0), dst: Operand.register(5)},
				Instruction{op: .end, lhs: Operand.register(5)},
			]
			bytecode_length: 2
		}
		selected := []&Executable{len: native_startup_batch_functions + 1, init: executable}
		mut pch := ''
		for index, expected in executable.constants {
			executable.instructions[0].lhs = Operand.constant(u32(index))
			build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
			if build.preamble_length == 0 || build.stats.cache_hit {
				panic('Expected an uncached batch eligible for a precompiled header')
			}
			source := os.read_file(os.join_path(build.job, 'code.c'))!
			header_digest := native_cache_digest_string(source[..build.preamble_length])
			header_path := os.join_path(directory, 'preamble-${header_digest}.pch')
			if index == 0 { pch = header_path }
			if header_path != pch { panic('The common header changed between batches') }
			if index == 2 { os.write_file(pch, 'invalid precompiled header')! }
			compile_ms := build.compile()!
			if os.is_file(pch) != (index != 2) {
				panic('Unexpected precompiled header state after batch ${index}')
			}
			compiled := build.load(compile_ms)!
			defer { dl.close(compiled.handle) }
			entry := compiled.entries[selected.len - 1]
			frame := ExecutionContext.create(6, executable.constants, 0)
			mut budget := u64(2)
			mut pc := u32(0)
			mut steps := u64(0)
			result := entry(unsafe { nil }, frame.values.data, &budget, 1, &pc,
				unexpected_preamble_bytecode, &steps, 0)
			if result != 0xffffffff || pc != 0xfffffffe || budget != 0 || steps != 2
				|| frame.values[register_return_value].as_i32() != expected.as_i32() {
				panic('Incorrect native result after compiling batch ${index}')
			}
		}
	}
}
