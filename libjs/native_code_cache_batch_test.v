// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn test_native_batch_candidates_keep_the_same_sorted_prefix() {
	for size in [0, 1, native_batch_receipt_limit, 2 * native_batch_receipt_limit,
		2 * native_batch_receipt_limit + 1, 4096] {
		for shared_prefix in [false, true] {
			mut pending := map[string]u8{}
			for index in 0 .. size {
				key := if index == 0 { '' }
					else if shared_prefix { 'a${size - index}' }
					else { native_cache_digest_string(index.str()) }
				pending[key] = 1
			}
			expected := pending.keys().sorted()
			selected := native_pending_batch_candidates(pending.keys())
			count := if size < native_batch_receipt_limit { size } else { native_batch_receipt_limit }
			assert selected[..count] == expected[..count]
			if size == 4096 && !shared_prefix && !native_sort_all_pending_keys {
				assert selected.len < expected.len
			}
		}
	}
}

fn test_native_batch_candidates_refine_only_the_border_bucket() {
	mut pending := map[string]u8{}
	for key in ['', 'a', 'aa', 'b', 'b\x00', 'b\x00z', 'b😀'] { pending[key] = 1 }
	for index in 0 .. 300 { pending['ba${index}'] = 1 }
	for index in 0 .. 600 { pending['bz${index}'] = 1 }
	for index in 0 .. 300 { pending['c${index}'] = 1 }
	expected := pending.keys().sorted()
	selected := native_pending_batch_candidates(pending.keys())
	assert selected[..native_batch_receipt_limit] == expected[..native_batch_receipt_limit]
	if !native_sort_all_pending_keys && native_refine_pending_key_prefix {
		assert selected.len == 306
		assert selected.last().starts_with('ba')
	}
}

fn test_native_cache_batches_leave_later_functions_pending_and_full_flush_finishes_them() {
	directory := os.join_path(os.temp_dir(), 'vox-native-batches-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut source := ''
	for i in 0 .. 140 { source += 'function f${i}(){return ${i}};f${i}();' }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 {
			'/usr/bin/clang'
		} else {
			'/usr/bin/false'
		})!
		mut script := Script.parse(source, vm.realm(), 'batched.js', unsafe { nil })!
		assert vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })!.as_double() == 139
		if visit == 0 {
			first := vm.flush_native_code_cache_batch()!
			assert first.compiler_invocations == 1 && first.compiled_executables == 128 && first.pending_executables == 13
			last := vm.flush_native_code_cache()!
			assert last.compiler_invocations == 2 && last.compiled_executables == 141 && last.pending_executables == 0
		} else {
			stats := vm.flush_native_code_cache()!
			assert stats.cache_hits == 141 && stats.cache_misses == 0 && stats.compiler_invocations == 0 && stats.pending_executables == 0
		}
		vm.close_native_code()!
	}
}
