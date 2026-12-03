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
