module libjs

// Translated from the Promise state machine in LibJS/Runtime/Promise.{h,cpp} and
// the module PromiseCapability record. JavaScript objects, resolving functions
// and reaction jobs are installed by promise_intrinsics.v. Module-only promises
// preserve their existing settled-state representation without a JS wrapper.

pub enum PromiseState {
	pending
	fulfilled
	rejected
}

pub enum RejectionOperation {
	reject
	handle
}

@[heap]
pub struct Promise {
pub mut:
	state      PromiseState // [[PromiseState]]
	is_handled bool         // [[PromiseIsHandled]]
	result     Value        // [[PromiseResult]]
	object ?&Object
	owner_vm ?&VM
mut:
	// The first observer requires no backing array. The separate presence
	// bit also represents a pair with no handlers and no result capability.
	first_reaction PromiseReactionPair
	has_first_reaction bool
	reaction_trace_depth u8
	reaction_trace_id u32
	additional_reactions []PromiseReactionPair
}

pub fn Promise.create(realm &Realm) &Promise {
	return &Promise{}
}

pub fn (promise &Promise) is_settled() bool {
	return promise.state == .fulfilled || promise.state == .rejected
}

pub fn (mut promise Promise) set_is_handled() {
	promise.is_handled = true
}

fn (mut promise Promise) append_pending_reaction(mut vm VM, pair PromiseReactionPair) {
	if promise.has_first_reaction {
		promise.additional_reactions << pair
	} else {
		promise.first_reaction = pair
		promise.has_first_reaction = true
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.inline_promise_reaction_pairs++ }
		}
	}
}

fn (mut promise Promise) clear_pending_reactions() {
	promise.first_reaction = PromiseReactionPair{}
	promise.has_first_reaction = false
	promise.additional_reactions = []
}

fn (mut promise Promise) enqueue_pending_reactions(mut vm VM, rejects bool, value Value) {
	if !promise.has_first_reaction { return }
	first := promise.first_reaction
	additional := promise.additional_reactions
	promise.clear_pending_reactions()
	enqueue_promise_reaction(mut vm, first.select(rejects), value, &promise)
	for pair in additional {
		enqueue_promise_reaction(mut vm, pair.select(rejects), value, &promise)
	}
}

// 27.2.1.4 FulfillPromise ( promise, value ), https://tc39.es/ecma262/#sec-fulfillpromise
pub fn (mut promise Promise) fulfill(value Value) {
	// 1. Assert: The value of promise.[[PromiseState]] is pending.
	if promise.state != .pending {
		panic('fulfill() called on a settled promise')
	}
	// 3. Set promise.[[PromiseResult]] to value.
	promise.result = value
	// 6. Set promise.[[PromiseState]] to fulfilled.
	promise.state = .fulfilled
	if mut vm := promise.owner_vm {
		if promise.reaction_trace_id != 0 {
			PromiseReactionTraceJob{promise_id: promise.reaction_trace_id}.emit(vm, false, .settled)
		}
		promise.enqueue_pending_reactions(mut vm, false, value)
	} else {
		promise.clear_pending_reactions()
	}
}

// 27.2.1.7 RejectPromise ( promise, reason ), https://tc39.es/ecma262/#sec-rejectpromise
pub fn (mut promise Promise) reject(mut vm VM, reason Value) {
	// 1. Assert: The value of promise.[[PromiseState]] is pending.
	if promise.state != .pending {
		panic('reject() called on a settled promise')
	}
	// 3. Set promise.[[PromiseResult]] to reason.
	promise.result = reason
	// 6. Set promise.[[PromiseState]] to rejected.
	promise.state = .rejected
	if promise.reaction_trace_id != 0 {
		PromiseReactionTraceJob{promise_id: promise.reaction_trace_id}.emit(vm, true, .settled)
		vm.trace_promise_rejection(promise.reaction_trace_id, reason)
	}
	// 7. If promise.[[PromiseIsHandled]] is false, perform HostPromiseRejectionTracker(promise, "reject").
	if !promise.is_handled {
		vm.host_promise_rejection_tracker(mut promise, RejectionOperation.reject)
	}
	promise.enqueue_pending_reactions(mut vm, true, reason)
}

// 27.2.1.1 PromiseCapability Records, https://tc39.es/ecma262/#sec-promisecapability-records
@[heap]
// Module loading permits absent resolving hooks; generic JavaScript capabilities
// retain their callable values in JSPromiseCapability.
pub struct PromiseCapability {
pub:
	promise &Promise
	resolve ?FunctionObject
	reject  ?FunctionObject
}

pub fn PromiseCapability.create(promise &Promise, resolve ?FunctionObject, reject ?FunctionObject) &PromiseCapability {
	return &PromiseCapability{
		promise: promise
		resolve: resolve
		reject:  reject
	}
}
