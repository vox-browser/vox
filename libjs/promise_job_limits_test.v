// SPDX-License-Identifier: BSD-2-Clause
module libjs

import platform

fn test_host_scheduled_promise_jobs_share_and_restore_native_execution_budgets() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	owner := vm
	job := fn [owner] () !Value {
		mut agent := unsafe { &VM(owner) }
		for _ in 0 .. 100 { agent.consume_execution_budget()! }
		return Value.from_i32(42)
	}
	vm.run_promise_job_with_limits(job, ExecutionLimits{max_instructions: 20}) or {
		assert thrown_value(err).as_object().error_message()?.contains('instruction budget')
		assert vm.run_promise_job_with_limits(job, ExecutionLimits{max_instructions: 200})!.as_double() == 42
		assert vm.external_budget_depth == 0 && !vm.instruction_budget_active
		return
	}
	assert false, 'Host-scheduled jobs must enforce their shared execution budget'
}

fn test_native_only_promise_job_results_remain_live_in_the_collected_heap() {
	if !platform.js_heap_enabled() { return }
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	owner := vm
	for throws in [false, true] {
		job := fn [owner, throws] () !Value {
			mut agent := unsafe { &VM(owner) }
			result := Value.from_string(agent.create_string(utf16_string('native-only Promise job result')))
			if throws { return throw_completion(result) }
			return result
		}
		mut caught := false
		value := vm.run_promise_job_with_limits(job, ExecutionLimits{max_instructions: 50}) or {
			assert is_throw_completion(err)
			caught = true
			thrown_value(err)
		}
		assert caught == throws
		assert platform.js_heap_keeps(value.as_string())
		platform.js_heap_collect()
		assert value.as_string().str() == 'native-only Promise job result'
	}
}
