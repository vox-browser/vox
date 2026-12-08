// SPDX-License-Identifier: BSD-2-Clause
module libjs

pub enum PromiseReactionTracePhase {
	enqueued
	started
	returned
	threw
	interrupted
}

// A tag selects reactions of an intrinsic promise without adding a reaction
// or consulting author-visible properties. The host receives only job metadata.
pub fn (capability &JSPromiseCapability) tag_promise_reactions(id u32) bool {
	if !capability.promise.is_object() { return false }
	mut promise := capability.promise.as_object().exotic_object_slots().promise_record or { return false }
	promise.reaction_trace_id = id
	return true
}

struct PromiseReactionTraceJob {
	promise_id u32
	job_id u64
}

@[inline]
fn (trace PromiseReactionTraceJob) emit(vm &VM, rejected bool, phase PromiseReactionTracePhase) {
	if trace.promise_id != 0 && vm.host_trace_promise_reaction != unsafe { nil } {
		vm.host_trace_promise_reaction(trace.promise_id, trace.job_id, rejected, phase)
	}
}
