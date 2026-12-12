module libjs

import os
import platform

const native_entry_cache_small_slots = 256
const native_entry_cache_large_slots = 1024
const native_entry_cache_expanded_slots = 4096
const native_entry_cache_large_shift = u8(54)
const native_entry_cache_expanded_shift = u8(52)
const native_entry_cache_growth_threshold = 512
const native_wide_entry_cache = os.getenv('VOX_LIBJS_NATIVE_WIDE_ENTRY_CACHE') != '0'
const native_adaptive_entry_cache = os.getenv('VOX_LIBJS_NATIVE_ADAPTIVE_ENTRY_CACHE') != '0'
const native_direct_entry_cache_read = os.getenv('VOX_LIBJS_NATIVE_DIRECT_ENTRY_CACHE_READ') != '0'
const native_entry_cache_slots = if native_wide_entry_cache {
	native_entry_cache_large_slots
} else {
	native_entry_cache_small_slots
}

struct NativeEntryCacheSlot {
	executable &Executable = unsafe { nil }
	entry NativeEntry = unsafe { nil }
mut:
	interpreted_calls u64
	metered_startup_calls u64
	metered_startup_work u64
}

$if test {
	__global native_entry_cache_disabled bool
	pub fn set_native_entry_cache_for_testing(enabled bool) { native_entry_cache_disabled = !enabled }
}

fn use_native_entry_cache() bool {
	$if test { if native_entry_cache_disabled { return false } }
	return true
}

@[inline]
fn native_small_entry_cache_slot(executable &Executable) int {
	address := u64(uint(executable))
	return int(((address >> 4) ^ (address >> 16)) & (native_entry_cache_small_slots - 1))
}

@[inline]
fn native_wide_entry_cache_slot(executable &Executable, shift u8) int {
	// Consecutive arena allocations can have a recurring stride. Mix the
	// aligned address before choosing the high bits for the slot.
	address := u64(uint(executable)) >> 4
	return int((address * u64(0x9e3779b97f4a7c15)) >> shift)
}

@[inline]
fn (tier &NativeTier) native_entry_cache_slot(executable &Executable) int {
	return if native_wide_entry_cache { native_wide_entry_cache_slot(executable, tier.entry_cache_shift) }
		else { native_small_entry_cache_slot(executable) }
}

@[inline]
fn (tier &NativeTier) native_entry_cache_record(executable &Executable) &NativeEntryCacheSlot {
	index := tier.native_entry_cache_slot(executable)
	if native_direct_entry_cache_read {
		// Allocation and growth set the table length and hash shift together.
		// Callers check that the table exists before resolving its live slot.
		return unsafe { &(&NativeEntryCacheSlot(tier.entry_cache.data))[index] }
	}
	return &tier.entry_cache[index]
}

fn (mut tier NativeTier) grow_native_entry_cache() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut grown := []NativeEntryCacheSlot{len: native_entry_cache_expanded_slots}
	// The old index is the new index's prefix. No two occupied old slots
	// collide here, so native entries and startup work both survive growth.
	for slot in tier.entry_cache {
		if slot.executable != unsafe { nil } {
			grown[native_wide_entry_cache_slot(slot.executable, native_entry_cache_expanded_shift)] = slot
		}
	}
	tier.entry_cache_shift = native_entry_cache_expanded_shift
	tier.entry_cache = grown
	if tier.diagnostics { tier.activity.entry_cache_growths++ }
}

fn (mut tier NativeTier) remember_native_entry(executable &Executable, entry NativeEntry) {
	// Keep an already-populated table coherent even when a test disables reads.
	if tier.entry_cache.len == 0 {
		if !use_native_entry_cache() { return }
		persistent := platform.enter_persistent()
		tier.entry_cache = []NativeEntryCacheSlot{len: native_entry_cache_slots}
		platform.leave_persistent(persistent)
		tier.entry_cache_shift = native_entry_cache_large_shift
		tier.entry_cache_displacements = 0
	}
	mut index := tier.native_entry_cache_slot(executable)
	if native_adaptive_entry_cache && native_wide_entry_cache
		&& tier.entry_cache.len == native_entry_cache_large_slots {
		previous := tier.entry_cache[index].executable
		if previous != unsafe { nil } && voidptr(previous) != voidptr(executable) {
			tier.entry_cache_displacements++
			if tier.entry_cache_displacements == native_entry_cache_growth_threshold {
				tier.grow_native_entry_cache()
				index = tier.native_entry_cache_slot(executable)
			}
		}
	}
	tier.entry_cache[index] = NativeEntryCacheSlot{
		executable: executable
		entry: entry
		interpreted_calls: if voidptr(entry) == unsafe { nil } { u64(1) } else { 0 }
	}
}

fn (mut tier NativeTier) set_native_entry(executable &Executable, entry NativeEntry) {
	tier.renew_memo_epoch()
	tier.entries[voidptr(executable)] = entry
	tier.remember_native_entry(executable, entry)
}

// Bulk publication refreshes a cached miss for this exact executable.
// Populate other slots when those executables are called, to keep hot slots.
fn (mut tier NativeTier) install_native_entry(executable &Executable, entry NativeEntry) {
	tier.renew_memo_epoch()
	tier.entries[voidptr(executable)] = entry
	if tier.entry_cache.len == 0 { return }
	index := tier.native_entry_cache_slot(executable)
	if voidptr(tier.entry_cache[index].executable) != voidptr(executable) { return }
	tier.entry_cache[index] = NativeEntryCacheSlot{executable: executable, entry: entry}
}

// The tier owns both table and library handles. Exact executable identity guards
// collisions. A nil entry can represent a resolved persistent cache miss.
// Writes refresh cached mappings, and closing the tier discards them with the handles.
fn (mut tier NativeTier) entry_for_execution(executable &Executable) ?NativeEntry {
	if tier.enabled && use_native_entry_cache() && tier.entry_cache.len != 0 {
		slot := tier.native_entry_cache_record(executable)
		if voidptr(slot.executable) == voidptr(executable) {
			if tier.profiling { tier.observe(executable) }
			if voidptr(slot.entry) == unsafe { nil } {
				if tier.diagnostics { tier.activity.entry_cache_misses_reused++ }
				return none
			}
			if tier.diagnostics { tier.activity.entry_cache_hits++ }
			return slot.entry
		}
		if tier.diagnostics && slot.executable != unsafe { nil } { tier.activity.entry_cache_collisions++ }
	}
	if tier.persistent != none { tier.prepare_cached_entry(executable, true) }
	if tier.profiling { tier.observe(executable) }
	if !tier.enabled { return none }
	if entry := tier.entries[voidptr(executable)] {
		tier.remember_native_entry(executable, entry)
		return entry
	}
	return none
}

// The interpreter's entry: the same lookup as entry_for_execution, with the
// persisted lookup index consulted before an executable's first record lookup.
fn (mut vm VM) native_entry_for_execution(mut tier NativeTier, executable &Executable) ?NativeEntry {
	if tier.enabled && use_native_entry_cache() && tier.entry_cache.len != 0 {
		mut slot := tier.native_entry_cache_record(executable)
		if voidptr(slot.executable) == voidptr(executable) {
			if tier.profiling { tier.observe(executable) }
			if voidptr(slot.entry) == unsafe { nil } {
				slot.interpreted_calls++
				if slot.interpreted_calls == native_eager_startup_calls {
					tier.note_eager_startup_candidate(executable)
				}
				if tier.diagnostics { tier.activity.entry_cache_misses_reused++ }
				return none
			}
			if tier.diagnostics { tier.activity.entry_cache_hits++ }
			tier.memoize_native_entry(executable, slot.entry, vm.has_compiler_validation(executable, 0))
			return slot.entry
		}
		if tier.diagnostics && slot.executable != unsafe { nil } { tier.activity.entry_cache_collisions++ }
	}
	if mut cache := tier.persistent {
		if cache.collect_cold_executables {
			tier.prepare_cached_entry(executable, true)
		} else {
			outcome, lookup_key := vm.native_lookup_entry(mut tier, mut cache, executable)
			match outcome {
				.hit {}
				.missed {
					tier.prepare_cached_entry(executable, true)
					vm.learn_native_lookup_entry(tier, executable, lookup_key)
				}
				.skipped { tier.prepare_cached_entry(executable, true) }
			}
		}
	}
	if tier.profiling { tier.observe(executable) }
	if !tier.enabled { return none }
	if entry := tier.entries[voidptr(executable)] {
		tier.remember_native_entry(executable, entry)
		tier.memoize_native_entry(executable, entry, vm.has_compiler_validation(executable, 0))
		return entry
	}
	// Only cache a miss after the persistent cache recorded the executable.
	// A later batch installs its entry through set_native_entry, replacing
	// the miss. Executables that are still ineligible are checked again.
	if cache := tier.persistent {
		if voidptr(executable) in cache.keys {
			tier.remember_native_entry(executable, unsafe { nil })
		}
	}
	return none
}
