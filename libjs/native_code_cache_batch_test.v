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

fn test_pending_native_index_preserves_order_across_insertion_removal_and_retry() {
	mut cache := NativeCodeCache{}
	executable := &Executable{}
	for i in 0 .. 512 {
		cache.set_pending_executable(native_cache_digest_string(i.str()), executable)
	}
	assert (cache.pending_key_index != unsafe { nil }) == (index_native_pending_keys && !native_sort_all_pending_keys)
	for i in 0 .. 13 {
		expected := cache.pending.keys().sorted()
		count := if expected.len < native_batch_receipt_limit { expected.len } else { native_batch_receipt_limit }
		candidates := cache.pending_batch_candidates()
		assert candidates[..count] == expected[..count]
		assert cache.pending_batch_candidates() == candidates
		if count == 0 { break }

		// A hot batch can remove a key beyond the regular prefix. Requeue
		// it along with a key preceding the remainder of the prefix.
		hot := expected.last()
		cache.remove_pending_executable(hot)
		cache.set_pending_executable(hot, executable)
		replacement := &Executable{bytecode_length: u32(i + 1)}
		cache.set_pending_executable(hot, replacement)
		assert voidptr(cache.pending[hot]!) == voidptr(replacement)
		for key in expected[..count] {
			cache.remove_pending_executable(key)
		}
		if i < 4 {
			cache.set_pending_executable('0-${i}', executable)
			for offset in 0 .. 60 {
				cache.set_pending_executable(native_cache_digest_string('${i}:${offset}'), executable)
			}
		}
	}
	assert cache.pending.len == 0
	assert cache.pending_batch_candidates().len == 0
}

fn test_native_batch_recovers_from_a_stale_pending_key_index() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	executable := &Executable{
		instructions: [Instruction{op: .end, lhs: Operand.constant(0)}]
		bytecode_length: 1
		registers_and_locals_count: reserved_register_count
		constants: [js_undefined()]
	}
	for empty_index in [false, true] {
		mut cache := NativeCodeCache{
			pending_key_index: &NativePendingKeyIndex{}
		}
		cache.pending['b-live'] = executable
		cache.pending['c-live'] = executable
		if !empty_index {
			cache.pending_key_index.add('b-live')
			cache.pending_key_index.add('b-stale')
		}

		keys, selected := cache.select_batch(vm)!
		assert keys == ['b-live', 'c-live']
		assert selected.len == keys.len
		assert cache.pending_key_index == unsafe { nil }
		assert cache.stats.pending_index_recoveries == 1
		for key in keys {
			cache.remove_pending_executable(key)
		}
		assert cache.pending.len == 0

		// Later submissions still join the queue after recovery.
		for i in 0 .. 2 * native_batch_receipt_limit + 1 {
			cache.set_pending_executable(native_cache_digest_string(i.str()), executable)
		}
		assert cache.pending_key_index == unsafe { nil }
		candidates, _ := cache.select_batch(vm)!
		expected := cache.pending.keys().sorted()
		assert candidates == expected[..native_batch_receipt_limit]
		assert cache.stats.pending_index_recoveries == 1
	}
}

fn test_native_cache_batches_leave_later_functions_pending_and_full_flush_finishes_them() {
	directory := os.join_path(os.temp_dir(), 'vox-native-batches-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut source := ''
	for i in 0 .. 300 { source += 'function f${i}(){return ${i}};f${i}();' }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 {
			'/usr/bin/clang'
		} else {
			'/usr/bin/false'
		})!
		mut script := Script.parse(source, vm.realm(), 'batched.js', unsafe { nil })!
		assert vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })!.as_double() == 299
		if visit == 0 {
			first := vm.flush_native_code_cache_batch()!
			assert first.compiler_invocations == 1 && first.compiled_executables == 128 && first.pending_executables == 173
			last := vm.flush_native_code_cache()!
			assert last.compiler_invocations == 3 && last.compiled_executables == 301 && last.pending_executables == 0
		} else {
			stats := vm.flush_native_code_cache()!
			assert stats.cache_hits == 301 && stats.cache_misses == 0 && stats.compiler_invocations == 0 && stats.pending_executables == 0
		}
		vm.close_native_code()!
	}
}
