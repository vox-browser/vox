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

pub struct PromiseTraceRejection {
pub:
	kind             string
	error_source     ?PromiseTraceSource
	rejection_source ?PromiseTraceSource
}

pub struct PromiseTraceSource {
pub:
	filename Utf16String
	line     u32
	column   u32
}

fn (location SourceCodeRange) promise_trace_source() ?PromiseTraceSource {
	filename := location.filename()
	if filename.is_empty() { return none }
	return PromiseTraceSource{filename: filename, line: location.start.line, column: location.start.column}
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

fn (vm &VM) trace_promise_rejection(promise_id u32, reason Value) {
	if vm.host_trace_promise_rejection == unsafe { nil } { return }
	tag := reason.tag()
	mut kind := match tag {
		.int32, .double { 'number' }
		else { tag.str() }
	}
	mut error_source := ?PromiseTraceSource(none)
	if reason.is_object() {
		// Native error data is independent of author-defined name, message and
		// stack properties. Do not call accessors or stringify the reason.
		if error_data := reason.as_object().slots.error_data {
			kind = if name := error_data.host_name {
				text := name.str()
				if text in ['AbortError', 'DataCloneError', 'InvalidStateError', 'NetworkError',
					'NotAllowedError', 'NotSupportedError', 'OperationError', 'SecurityError', 'TimeoutError'] {
					text
				} else {
					'DOMException'
				}
			} else {
				error_data.kind.name()
			}
			for frame in error_data.traceback {
				if location := frame.cached_source_range {
					if source := location.promise_trace_source() {
						error_source = source
						break
					}
				}
			}
		}
	}
	mut rejection_source := ?PromiseTraceSource(none)
	for frame in vm.stack_trace() {
		if location := frame.source_range {
			if source := location.promise_trace_source() {
				rejection_source = source
				break
			}
		}
	}
	vm.host_trace_promise_rejection(promise_id, PromiseTraceRejection{kind: kind, error_source: error_source,
		rejection_source: rejection_source})
}
