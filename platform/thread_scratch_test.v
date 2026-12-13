module platform

fn scratch_worker() int {
	mut scratch := begin_thread_scratch('worker temporary')
	bytes := []u8{len: 1024, init: 19}
	result := int(bytes[0]) + int(bytes[bytes.len - 1])
	scratch.finish()
	return result
}

fn test_thread_scratch_can_retire_independently_on_workers() {
	mut workers := []thread int{}
	for _ in 0 .. 4 { workers << spawn scratch_worker() }
	for worker in workers {
		assert worker.wait() == 38
	}
}

fn test_thread_scratch_can_copy_a_result_out_before_release() {
	mut scratch := begin_thread_scratch('temporary error')
	message := 'owned error ${73}'
	scratch.leave()
	owned := message.clone()
	scratch.finish()
	scratch.finish()
	assert owned == 'owned error 73'
}

fn suspended_scratch_worker() int {
	outer := begin_thread_scratch('suspend enclosing caller')
	defer { outer.finish() }
	workspace := begin_thread_scratch('suspended worker scratch')
	scratch_bytes := []u8{len: 2 * 1024 * 1024, init: 17}
	workspace.suspend()
	kept := []u8{len: 4 * 1024 * 1024, init: 29}
	workspace.resume()
	new_scratch := []u8{len: 512 * 1024, init: 11}
	assert scratch_bytes.last() == 17
	workspace.suspend()
	keep_more := []u8{len: 8 * 1024 * 1024, init: 37}
	workspace.resume()
	assert new_scratch.last() == 11
	workspace.suspend()
	workspace.finish()
	assert kept.first() == 29 && kept.last() == 29
	assert keep_more.first() == 37 && keep_more.last() == 37
	return int(kept.last()) + int(keep_more.last())
}

fn test_suspended_scratch_resumes_after_its_worker_caller_grows() {
	worker := spawn suspended_scratch_worker()
	assert worker.wait() == 66
}

fn scratch_persistent_worker() int {
	outer := begin_thread_scratch('persistent outer scratch')
	inner := begin_thread_scratch('persistent inner scratch')
	$if prealloc {
		assert transient_arena_entered()
	}
	entry := enter_persistent()
	kept := []u8{len: 20 * 1024 * 1024, init: 37}
	nested := enter_persistent()
	message := 'persistent result ${kept[0]}'
	leave_persistent(nested)
	leave_persistent(entry)
	inner.finish()
	outer.finish()
	$if prealloc {
		assert thread_arena_usage().used >= kept.len
	}
	assert message == 'persistent result 37'
	return int(kept[0]) + int(kept[kept.len - 1])
}

fn test_persistent_allocations_escape_nested_thread_scratch() {
	assert scratch_persistent_worker() == 74
	worker := spawn scratch_persistent_worker()
	assert worker.wait() == 74
}

// A worker analyzes many items in one rewound scratch, publishing each result
// into its enclosing scope between rewinds, as css prepared invalidation does.
fn rewound_scratch_worker() bool {
	outer := begin_thread_scratch('rewind enclosing results')
	mut results := []string{}
	work := begin_thread_scratch('rewound item scratch')
	mut capacity := u64(0)
	for item_number in 0 .. 200 {
		if item_number > 0 && !work.rewind() { return false }
		fill := u8(item_number)
		temporary := []u8{len: 64 * 1024, init: fill}
		item := 'item-${item_number}-${temporary.last()}'
		work.leave()
		// The enclosing scope grows while the item scratch is left.
		results << item.clone()
		results << []u8{len: 4096, init: 7}.bytestr()
		$if prealloc {
			size := u64(unsafe { prealloc_scope_allocated_size(work.lease.scope) })
			if item_number == 1 { capacity = size }
			// Later items reuse the scratch's blocks instead of adding more.
			if item_number > 1 && size > capacity { return false }
		}
	}
	work.finish()
	ok := results.len == 400 && results[0] == 'item-0-0' && results[398] == 'item-199-199'
		&& results[399].len == 4096
	outer.finish()
	return ok
}

fn test_rewound_scratch_reuses_its_blocks_while_the_enclosing_scope_grows() {
	mut workers := []thread bool{}
	for _ in 0 .. 3 { workers << spawn rewound_scratch_worker() }
	for worker in workers {
		ok := worker.wait()
		assert ok
	}
}
