module main

fn test_a_settled_page_is_collected_once_and_then_left_alone() {
	mut policy := SettledHeapPolicy{}
	assert policy.activity() == 5000
	collect, next := policy.check(true, 20 << 20)
	assert collect && next == 10_000
	policy.idle_collection(20 << 20)
	again, stop := policy.check(true, i64(20 << 20) + settled_heap_minimum_bytes - 1)
	assert !again && stop == 0
}

fn test_only_idle_collections_count() {
	// Collections at the end of JavaScript tasks keep WeakRef targets, so a
	// page whose last one came just before it settled still needs an idle one.
	mut policy := SettledHeapPolicy{}
	policy.idle_collection(50 << 20)
	policy.activity()
	collect, _ := policy.check(true, 80 << 20)
	assert collect
}

fn test_a_busy_page_is_checked_again_without_collecting() {
	mut policy := SettledHeapPolicy{}
	policy.activity()
	for _ in 0 .. 3 {
		collect, next := policy.check(false, 100 << 20)
		assert !collect && next == 5000
	}
	collect, _ := policy.check(true, 100 << 20)
	assert collect
}

fn test_a_page_that_keeps_allocating_is_collected_less_and_less_often() {
	mut policy := SettledHeapPolicy{}
	policy.activity()
	mut delays := []int{}
	for round in 1 .. 8 {
		collect, next := policy.check(true, round * settled_heap_minimum_bytes)
		assert collect
		policy.idle_collection(round * settled_heap_minimum_bytes)
		delays << next
	}
	assert delays == [10_000, 20_000, 40_000, 80_000, 160_000, 160_000, 160_000]
	assert policy.activity() == 5000
}

fn test_recent_task_collection_can_merge_one_idle_scan_with_settled_cleanup() {
	mut policy := SettledHeapPolicy{}
	total := js_heap_collection_growth * 4
	policy.idle_collection(total)
	assert !policy.defer_recent_scan(total + settled_heap_minimum_bytes - 1, 0)
	next := total * 2
	assert !policy.defer_recent_scan(next, js_heap_collection_growth)
	assert policy.defer_recent_scan(next, js_heap_collection_growth - 1)
	assert policy.activity() == settled_heap_first_delay_ms
	assert !policy.defer_recent_scan(next, 0)
	collect, _ := policy.check(true, next)
	assert collect
	policy.idle_collection(next)
	assert policy.defer_recent_scan(next + settled_heap_minimum_bytes, 0)
}
