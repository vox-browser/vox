module browserjs

// The worker realm reuses neither its globals nor its exceptions in the
// owning thread's runtime; only parsed code is shared through the group.
const warmup_factory = '(function(data){if(data===null)throw new TypeError("no host data");globalThis.factoryRuns=(globalThis.factoryRuns||0)+1;function scale(value){return value*data.factor}globalThis.scaled=[1,2,3].map(scale);return data.factor})'

fn test_a_worker_parses_a_host_factory_into_the_owning_thread_group() {
	$if !darwin && !linux { return }
	// Create the group on this thread, as the browser does before AppKit.
	group := retain_agent_group()
	assert group != unsafe { nil }
	worker := spawn warm_agent_group(group, warmup_factory)
	assert worker.wait()
	mut runtime := Runtime.create()
	defer { runtime.close() }
	assert runtime.evaluate_host('typeof factoryRuns')! == 'undefined'
	runtime.initialize_host_from_json(warmup_factory, '{"factor":7}')!
	assert runtime.evaluate_host('factoryRuns===1&&scaled.join()==="7,14,21"')! == 'true'
	// A second runtime of the same thread gets its own realm.
	mut other := Runtime.create()
	defer { other.close() }
	assert other.evaluate_host('typeof scaled')! == 'undefined'
	other.initialize_host_from_json(warmup_factory, '{"factor":-1}')!
	assert other.evaluate_host('factoryRuns===1&&scaled.join()==="-1,-2,-3"')! == 'true'
	assert runtime.evaluate_host('scaled.join()')! == '7,14,21'
}

fn test_warming_tolerates_sources_that_are_not_factories_or_throw() {
	$if !darwin && !linux { return }
	for source in ['42', 'throw new Error("program")', '(function(){throw "call"})', '(function(', ''] {
		group := retain_agent_group()
		assert group != unsafe { nil }
		worker := spawn warm_agent_group(group, source)
		called := worker.wait()
		assert called == (source == '(function(){throw "call"})'), source
	}
	mut runtime := Runtime.create()
	defer { runtime.close() }
	assert runtime.evaluate_host('typeof Error')! == 'function'
	assert !warm_agent_group(unsafe { nil }, warmup_factory)
}
