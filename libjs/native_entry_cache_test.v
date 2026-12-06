module libjs

import os
import platform
import rand

fn entry_cache_a(_ voidptr, _ voidptr, _ &u64, _ u8, _ &u32, _ fn (voidptr, u32) u32, _ &u64, _ u32) u32 { return 0xffffffff }
fn entry_cache_b(_ voidptr, _ voidptr, _ &u64, _ u8, _ &u32, _ fn (voidptr, u32) u32, _ &u64, _ u32) u32 { return 0xffffffff }

fn test_native_entry_cache_checks_identity_collisions_updates_and_disabled_execution() {
	defer { set_native_entry_cache_for_testing(true) }
	mut tier := NativeTier{enabled: true, profiling: false, diagnostics: true}
	mut by_slot := map[int]&Executable{}
	mut first := unsafe { &Executable(nil) }
	mut second := unsafe { &Executable(nil) }
	for _ in 0 .. native_entry_cache_slots + 1 {
		executable := &Executable{}
		slot := tier.native_entry_cache_slot(executable)
		if previous := by_slot[slot] { first = previous; second = executable; break }
		by_slot[slot] = executable
	}
	assert first != unsafe { nil } && second != unsafe { nil }
	tier.set_native_entry(first, entry_cache_a)
	tier.install_native_entry(second, entry_cache_b)
	slot := tier.native_entry_cache_slot(first)
	assert voidptr(tier.entry_cache[slot].executable) == voidptr(first)
	assert voidptr(tier.entry_for_execution(first)?) == voidptr(entry_cache_a)
	assert voidptr(tier.entry_for_execution(second)?) == voidptr(entry_cache_b)
	assert tier.activity.entry_cache_collisions == 1
	tier.remember_native_entry(second, unsafe { NativeEntry(nil) })
	tier.install_native_entry(second, entry_cache_b)
	assert voidptr(tier.entry_cache[slot].entry) == voidptr(entry_cache_b)
	assert voidptr(tier.entry_for_execution(second)?) == voidptr(entry_cache_b)
	set_native_entry_cache_for_testing(false)
	tier.set_native_entry(second, entry_cache_a)
	set_native_entry_cache_for_testing(true)
	assert voidptr(tier.entry_for_execution(second)?) == voidptr(entry_cache_a)
	tier.enabled = false
	assert tier.entry_for_execution(second) == none
	tier.enabled = true
	missing := &Executable{}
	assert tier.entry_for_execution(missing) == none
	tier.set_native_entry(missing, entry_cache_b)
	assert voidptr(tier.entry_for_execution(missing)?) == voidptr(entry_cache_b)
}

fn test_native_entry_cache_is_bounded_rooted_and_does_not_allocate_per_hit() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.native_tier = &NativeTier{enabled: true, profiling: false}
	mut tier := vm.native_tier?
	for _ in 0 .. 256 { tier.set_native_entry(&Executable{}, entry_cache_a) }
	assert tier.entry_cache.len == native_entry_cache_slots
	roots := vm.heap_roots()
	for slot in tier.entry_cache { if slot.executable != unsafe { nil } { assert roots.contains(voidptr(slot.executable)) } }
	executable := &Executable{}
	tier.set_native_entry(executable, entry_cache_b)
	before := platform.thread_arena_usage().used
	for _ in 0 .. 100000 { assert voidptr(tier.entry_for_execution(executable)?) == voidptr(entry_cache_b) }
	$if prealloc { assert platform.thread_arena_usage().used - before < 4096 }
	assert tier.entry_cache.len == native_entry_cache_slots
}

fn test_native_entry_cache_keeps_more_cold_call_history_separate() {
	mut by_small_slot := map[int]&Executable{}
	mut first := unsafe { &Executable(nil) }
	mut second := unsafe { &Executable(nil) }
	for _ in 0 .. native_entry_cache_large_slots + 1 {
		executable := &Executable{}
		small_slot := native_small_entry_cache_slot(executable)
		if previous := by_small_slot[small_slot] {
			if native_wide_entry_cache_slot(previous, native_entry_cache_large_shift)
				!= native_wide_entry_cache_slot(executable, native_entry_cache_large_shift) {
				first = previous
				second = executable
				break
			}
		}
		by_small_slot[small_slot] = executable
	}
	assert first != unsafe { nil } && second != unsafe { nil }
	mut vm := VM.create()
	mut cache := &NativeCodeCache{collect_cold_executables: true}
	cache.keys[voidptr(first)] = ''
	cache.keys[voidptr(second)] = ''
	mut tier := &NativeTier{enabled: true, profiling: false, persistent: cache}
	tier.remember_native_entry(first, unsafe { NativeEntry(nil) })
	for _ in 0 .. 15 { assert vm.native_entry_for_execution(mut tier, first) == none }
	tier.remember_native_entry(second, unsafe { NativeEntry(nil) })
	for _ in 0 .. 3 { assert vm.native_entry_for_execution(mut tier, second) == none }
	candidates := cache.startup_candidates(tier, true, native_initial_startup_calls)
	if native_entry_cache_slots == native_entry_cache_large_slots {
		assert candidates.len == 2
		assert candidates.any(voidptr(it.executable) == voidptr(first) && it.calls == 16)
	} else {
		assert candidates.len == 1
	}
	assert candidates.any(voidptr(it.executable) == voidptr(second) && it.calls == 4)
}

fn test_native_entry_cache_grows_on_displacements_without_losing_startup_work() {
	if !native_wide_entry_cache { return }
	mut tier := NativeTier{enabled: true, profiling: false, diagnostics: true}
	mut seen := map[int]&Executable{}
	mut first := unsafe { &Executable(nil) }
	mut second := unsafe { &Executable(nil) }
	for _ in 0 .. native_entry_cache_expanded_slots + 1 {
		body := &Executable{}
		slot := tier.native_entry_cache_slot(body)
		if previous := seen[slot] {
			if native_wide_entry_cache_slot(previous, native_entry_cache_expanded_shift)
				!= native_wide_entry_cache_slot(body, native_entry_cache_expanded_shift) {
				first = previous
				second = body
				break
			}
		}
		seen[slot] = body
	}
	assert first != unsafe { nil } && second != unsafe { nil }
	mut pending := &Executable{}
	for tier.native_entry_cache_slot(pending) == tier.native_entry_cache_slot(first) {
		pending = &Executable{}
	}
	tier.remember_native_entry(pending, unsafe { nil })
	mut warm := &tier.entry_cache[tier.native_entry_cache_slot(pending)]
	warm.interpreted_calls = 21
	warm.metered_startup_calls = 19
	warm.metered_startup_work = 2000
	tier.set_native_entry(first, entry_cache_a)
	for index in 0 .. native_entry_cache_growth_threshold {
		if index % 2 == 0 {
			tier.set_native_entry(second, entry_cache_b)
		} else {
			tier.set_native_entry(first, entry_cache_a)
		}
	}
	cache_size := if native_adaptive_entry_cache { native_entry_cache_expanded_slots } else { native_entry_cache_large_slots }
	assert tier.entry_cache.len == cache_size
	assert tier.activity.entry_cache_growths == if native_adaptive_entry_cache { u64(1) } else { 0 }
	retained := tier.entry_cache[tier.native_entry_cache_slot(pending)]
	assert voidptr(retained.executable) == voidptr(pending)
	assert retained.interpreted_calls == 21 && retained.metered_startup_calls == 19
	assert retained.metered_startup_work == 2000
	tier.install_native_entry(pending, entry_cache_b)
	assert voidptr(tier.entry_for_execution(pending)?) == voidptr(entry_cache_b)
	assert voidptr(tier.entry_for_execution(first)?) == voidptr(entry_cache_a)
	assert voidptr(tier.entry_for_execution(second)?) == voidptr(entry_cache_b)
	assert tier.activity.entry_cache_collisions == if native_adaptive_entry_cache { u64(0) } else { 1 }
	// Loading a different library can discard the table and start over.
	tier.entry_cache = []
	tier.remember_native_entry(pending, entry_cache_b)
	assert tier.entry_cache.len == native_entry_cache_large_slots
	assert tier.entry_cache_shift == native_entry_cache_large_shift
	assert tier.entry_cache_displacements == 0
}

fn test_native_entry_cache_preserves_execution_and_tier_close_reopen() {
	defer { set_native_entry_cache_for_testing(true) }
	cache := os.join_path(os.temp_dir(), 'vox-entry-cache-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut setup := Script.parse('function add(a,b){return a+b}add(20,22)', vm.realm(), 'entry-cache.js', unsafe { nil })!
	for generation in 0 .. 2 {
		vm.profile_native_code()!
		assert vm.run(mut setup)!.as_double() == 42
		vm.compile_native_code(cache, if generation == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, 1)!
		for enabled in [false, true] {
			set_native_entry_cache_for_testing(enabled)
			vm.diagnose_native_code(true)!
			mut script := Script.parse('add(20,22)+add(20,22)', vm.realm(), 'entry-cache-check.js', unsafe { nil })!
			assert vm.run(mut script)!.as_double() == 84
			activity := vm.diagnose_native_code(false)!
			assert activity.entries > 0
			assert (activity.entry_cache_hits > 0) == enabled
		}
		vm.close_native_code()!
		assert vm.native_tier == none
		assert vm.run(mut setup)!.as_double() == 42
	}
}
