module libjs

fn test_native_startup_budget_excludes_nested_executable_work() {
	mut vm := VM.create()
	mut tier := &NativeTier{persistent: &NativeCodeCache{
		collect_cold_executables: true
		measure_startup_work: native_cache_startup_measured_work && native_cache_startup_work_score
			&& native_cache_prioritize_startup
	}}
	parent := &Executable{}
	mut child := &Executable{}
	for tier.native_entry_cache_slot(parent) == tier.native_entry_cache_slot(child) { child = &Executable{} }
	tier.remember_native_entry(parent, unsafe { nil })
	tier.remember_native_entry(child, unsafe { nil })
	vm.instruction_budget_active = true
	vm.instruction_budget = 1_000
	start_parent := vm.begin_native_startup_work(tier)
	if !native_cache_startup_measured_work || !native_cache_startup_work_score || !native_cache_prioritize_startup {
		assert start_parent.tier == unsafe { nil }
		return
	}
	vm.instruction_budget -= 3
	start_child := vm.begin_native_startup_work(tier)
	vm.instruction_budget -= 300
	vm.finish_native_startup_work(start_child, child)
	if native_wide_entry_cache {
		// The parent started in the original table. Its metered work must
		// land in the same executable's record after relocation.
		tier.grow_native_entry_cache()
	}
	vm.instruction_budget -= 4
	vm.finish_native_startup_work(start_parent, parent)
	assert tier.entry_cache[tier.native_entry_cache_slot(parent)].metered_startup_work == 7
	assert tier.entry_cache[tier.native_entry_cache_slot(child)].metered_startup_work == 300
	assert tier.startup_accounted_work == 307
}

fn test_native_startup_score_uses_the_ordinary_estimate_for_unmetered_calls() {
	slot := NativeEntryCacheSlot{interpreted_calls: 10, metered_startup_calls: 3, metered_startup_work: 450}
	score := native_startup_candidate_score(&slot, 12)
	if native_cache_startup_measured_work && native_cache_startup_work_score {
		assert score == 534
	} else {
		assert score == native_startup_score(10, 12, native_cache_startup_work_score)
	}
}

fn test_eager_startup_eligibility_requires_repeated_own_work() {
	mut slot := NativeEntryCacheSlot{
		interpreted_calls: 8
		metered_startup_calls: 1
		metered_startup_work: native_startup_batch_instructions
	}
	assert !slot.has_eager_startup_work()
	slot.metered_startup_calls = 2
	slot.metered_startup_work--
	assert !slot.has_eager_startup_work()
	slot.metered_startup_work++
	assert slot.has_eager_startup_work()
}

fn test_startup_work_meter_stops_after_its_last_candidate_selection() {
	mut vm := VM.create()
	mut cache := &NativeCodeCache{
		collect_cold_executables: true
		measure_startup_work: true
		eager_startup_batches: native_eager_startup_batch_limit - 1
	}
	mut tier := &NativeTier{persistent: cache}
	body := &Executable{}
	tier.remember_native_entry(body, unsafe { nil })
	vm.instruction_budget_active = true
	vm.instruction_budget = 200
	cache.stop_startup_meter_if_unused()
	assert vm.begin_native_startup_work(tier).tier != unsafe { nil }

	// Selecting the last eager job can precede its installation. If no
	// batch has installed code yet, the first quiet job could still rank.
	cache.eager_startup_batches++
	cache.stop_startup_meter_if_unused()
	assert vm.begin_native_startup_work(tier).tier != unsafe { nil }

	cache.stats.compiled_executables = 1
	cache.stop_startup_meter_if_unused()
	waiting_for_quiet := native_cache_quiet_hot_batch && native_cache_map_quiet_startup
	assert (vm.begin_native_startup_work(tier).tier != unsafe { nil }) == (!stop_unused_native_startup_meter || waiting_for_quiet)
	cache.quiet_hot_batch_attempted = true
	cache.stop_startup_meter_if_unused()
	assert (vm.begin_native_startup_work(tier).tier == unsafe { nil }) == stop_unused_native_startup_meter
	assert cache.collect_cold_executables
}
