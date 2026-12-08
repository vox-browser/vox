// SPDX-License-Identifier: BSD-2-Clause
module libjs

pub enum PromiseReactionTracePhase {
	enqueued
	started
	returned
	threw
	interrupted
	settled
	async_suspended
	async_resumed
}

pub enum PromiseTraceLink {
	then_result
	adoption_target
	async_result
}

const promise_trace_depth_limit = u8(8)

// A tag selects reactions of an intrinsic promise without adding a reaction
// or consulting author-visible properties. The host receives only job metadata.
pub fn (capability &JSPromiseCapability) tag_promise_reactions(id u32) bool {
	if !capability.promise.is_object() { return false }
	mut promise := capability.promise.as_object().exotic_object_slots().promise_record or { return false }
	promise.reaction_trace_id = id
	return true
}

fn (capability &JSPromiseCapability) trace_id() u32 {
	if !capability.promise.is_object() { return 0 }
	promise := capability.promise.as_object().exotic_object_slots().promise_record or { return 0 }
	return promise.reaction_trace_id
}

fn (vm &VM) link_traced_capability(parent &Promise, capability &JSPromiseCapability, kind PromiseTraceLink) {
	if parent.reaction_trace_id == 0 || capability == unsafe { nil } || !capability.promise.is_object() { return }
	mut target := capability.promise.as_object().exotic_object_slots().promise_record or { return }
	vm.link_traced_promise(parent, mut target, kind)
}

fn (vm &VM) link_traced_promise(parent &Promise, mut target Promise, kind PromiseTraceLink) {
	if parent.reaction_trace_id == 0 || parent.reaction_trace_depth >= promise_trace_depth_limit
		|| target.reaction_trace_id != 0 || target.state != .pending || vm.host_link_traced_promise == unsafe { nil } { return }
	target.reaction_trace_id = vm.host_link_traced_promise(parent.reaction_trace_id, kind)
	target.reaction_trace_depth = parent.reaction_trace_depth + u8(1)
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
