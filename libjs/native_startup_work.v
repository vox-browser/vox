module libjs

import os

const stop_unused_native_startup_meter = os.getenv('VOX_LIBJS_STOP_UNUSED_NATIVE_STARTUP_METER') != '0'

struct NativeStartupWork {
	tier &NativeTier = unsafe { nil }
	budget u64
	accounted u64
}

// Only eager batches, the first ordinary batch and the optional quiet hot
// batch rank candidates using measured calls. Keep collecting cold keys
// independently so later batches still compile eligible bodies.
fn (mut cache NativeCodeCache) stop_startup_meter_if_unused() {
	if !stop_unused_native_startup_meter || !cache.measure_startup_work
		|| cache.eager_startup_batches < native_eager_startup_batch_limit
		|| cache.stats.compiled_executables == 0 {
		return
	}
	if native_cache_quiet_hot_batch && native_cache_map_quiet_startup && !cache.quiet_hot_batch_attempted {
		return
	}
	cache.measure_startup_work = false
}

// A repeated loop can spend at least one batch's worth of bytecode work
// before it reaches the usual call count. Charge only measured own work.
@[inline]
fn (slot &NativeEntryCacheSlot) has_eager_startup_work() bool {
	return slot.metered_startup_calls >= native_initial_startup_calls
		&& slot.metered_startup_work >= native_startup_batch_instructions
}

@[inline]
fn (vm &VM) begin_native_startup_work(tier &NativeTier) NativeStartupWork {
	if !vm.instruction_budget_active {
		return NativeStartupWork{}
	}
	cache := tier.persistent or { return NativeStartupWork{} }
	if !cache.measure_startup_work || !cache.collect_cold_executables || tier.entry_cache.len == 0 {
		return NativeStartupWork{}
	}
	return NativeStartupWork{
		tier: tier
		budget: vm.instruction_budget
		accounted: tier.startup_accounted_work
	}
}

fn (vm &VM) finish_native_startup_work(work NativeStartupWork, executable &Executable) {
	if vm.instruction_budget >= work.budget { return }
	mut tier := unsafe { &NativeTier(work.tier) }
	spent := work.budget - vm.instruction_budget
	nested := tier.startup_accounted_work - work.accounted
	if nested >= spent { return }
	direct := spent - nested
	// Account for native and interpreted children alike. Their work has
	// already consumed the shared budget and must not inflate their callers.
	tier.startup_accounted_work += direct
	// Nested calls can grow the table. Resolve the slot in the live table.
	mut slot := tier.native_entry_cache_record(executable)
	if voidptr(slot.executable) != voidptr(executable) || voidptr(slot.entry) != unsafe { nil }
		|| slot.metered_startup_calls >= slot.interpreted_calls {
		return
	}
	had_eager_work := native_cache_eager_work_eligibility && slot.has_eager_startup_work()
	slot.metered_startup_calls++
	weight := if direct < native_startup_batch_instructions { direct } else { u64(native_startup_batch_instructions) }
	slot.metered_startup_work = add_native_startup_work(slot.metered_startup_work, weight)
	if native_cache_eager_work_eligibility && !had_eager_work
		&& slot.interpreted_calls < native_eager_startup_calls && slot.has_eager_startup_work() {
		tier.note_eager_startup_candidate(executable)
	}
	if tier.diagnostics {
		tier.activity.metered_startup_calls++
		tier.activity.metered_startup_work += direct
	}
}

@[inline]
fn add_native_startup_work(current u64, additional u64) u64 {
	maximum := ~u64(0)
	return if current > maximum - additional { maximum } else { current + additional }
}

fn native_startup_candidate_score(slot &NativeEntryCacheSlot, length int) u64 {
	if !native_cache_startup_measured_work || !native_cache_startup_work_score
		|| slot.metered_startup_calls == 0 {
		return native_startup_score(slot.interpreted_calls, length, native_cache_startup_work_score)
	}
	unmetered := slot.interpreted_calls - slot.metered_startup_calls
	estimated := native_startup_score(unmetered, length, true)
	return add_native_startup_work(estimated, slot.metered_startup_work)
}
