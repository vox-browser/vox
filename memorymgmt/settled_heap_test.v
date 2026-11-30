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
