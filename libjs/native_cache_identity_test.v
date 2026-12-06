module libjs

import os
import platform
import rand

fn test_development_native_cache_identity_tracks_binary_bytes_and_rejects_missing_identity() {
	directory := os.join_path(os.temp_dir(), 'vox-native-identity-' + rand.uuid_v4())
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'executable')
	os.write_file(path, 'first generator and value layout')!
	first := native_cache_binary_abi(path)!
	assert native_cache_binary_abi(path)! == first
	os.write_file(path, 'second generator and value layout')!
	assert native_cache_binary_abi(path)! != first
	os.rm(path)!
	if _ := native_cache_binary_abi(path) {
		assert false, 'An unreadable executable must not share a native cache identity'
	}
}

fn test_native_cache_identity_uses_the_process_executable_even_with_an_injected_library() {
	executable := native_cache_executable()!
	assert os.is_file(executable)
	assert executable == os.real_path(os.args[0])
	$if !prod {
		assert native_cache_abi()! == native_cache_binary_abi(executable)!
	}
}

fn matching_native_cache_identity(expected string) bool {
	mut scratch := platform.begin_thread_scratch('Native cache identity test')
	defer { scratch.finish() }
	actual := native_cache_abi_in_scratch() or { return false }
	return actual == expected
}

fn test_production_native_cache_identity_survives_concurrent_scratch_owners() {
	$if prod {
		expected := native_cache_abi()!
		assert valid_native_digest(expected)
		mut workers := []thread bool{}
		for _ in 0 .. 4 {
			workers << spawn matching_native_cache_identity(expected)
		}
		for worker in workers {
			assert worker.wait()
		}
		// The first scratch owner has retired. A later request still sees the
		// original digest and receives its own writable string buffer.
		actual := native_cache_abi_in_scratch()!
		assert actual == expected
		unsafe { actual.str[0] ^= 1 }
		assert native_cache_abi_in_scratch()! == expected
	}
}
