// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform

// Promise.cpp, PromiseConstructor.cpp and PromisePrototype.cpp. Ordinary
// constructor/resolution/reaction paths share the VM's FIFO job queue. Promise
// combinators use separate native entrypoints. Async/await uses the internal
// PerformPromiseThen path without an observable result capability.
@[heap]
pub struct JSPromiseCapability {
pub:
	promise Value
mut:
	resolve_ Value
	reject_  Value
	// A capability of the unmodified intrinsic %Promise% defers its resolving
	// functions (two native functions, ~1.4 KB) until a caller needs them as
	// values. Keep [[AlreadyResolved]] on the capability until the functions
	// need a shared record that can outlive it.
	deferred_promise &Promise               = unsafe { nil }
	deferred_state   &PromiseResolvingState = unsafe { nil }
	deferred_realm   &Realm                 = unsafe { nil }
	deferred_already_resolved bool
}

const eager_promise_resolving_functions = os.getenv('VOX_LIBJS_EAGER_PROMISE_RESOLVERS') == '1'
const defer_promise_resolution_state = os.getenv('VOX_LIBJS_DEFER_PROMISE_RESOLUTION_STATE') != '0'
const reuse_promise_property_reads = os.getenv('VOX_LIBJS_REUSE_PROMISE_PROPERTY_READS') != '0'
const pack_promise_records = os.getenv('VOX_LIBJS_PACK_PROMISE_RECORDS') != '0'
const promise_then_key = PropertyName.from_str('then')

pub fn JSPromiseCapability.new(promise Value, resolve Value, reject Value) &JSPromiseCapability {
	return &JSPromiseCapability{promise: promise, resolve_: resolve, reject_: reject}
}

// [[Resolve]] and [[Reject]] as callable values, created on first use.
pub fn (capability &JSPromiseCapability) resolve_function(mut vm VM) Value {
	capability.materialize_resolving_functions(mut vm)
	return capability.resolve_
}

pub fn (capability &JSPromiseCapability) reject_function(mut vm VM) Value {
	capability.materialize_resolving_functions(mut vm)
	return capability.reject_
}

fn (capability &JSPromiseCapability) materialize_resolving_functions(mut vm VM) {
	if capability.deferred_promise == unsafe { nil } || !capability.resolve_.is_undefined() { return }
	mut owner := unsafe { &JSPromiseCapability(capability) }
	if owner.deferred_state == unsafe { nil } {
		owner.deferred_state = &PromiseResolvingState{already_resolved: owner.deferred_already_resolved}
	}
	owner.resolve_, owner.reject_ = create_promise_resolving_functions_in(mut vm, capability.deferred_realm,
		capability.deferred_promise, owner.deferred_state)
}

// settle() for callers that return the call's completion value.
pub fn (capability &JSPromiseCapability) settle_value(mut vm VM, rejects bool, value Value) !Value {
	capability.settle(mut vm, rejects, value)!
	return js_undefined()
}

// Call(capability.[[Resolve]] or [[Reject]], undefined, « value »).
pub fn (capability &JSPromiseCapability) settle(mut vm VM, rejects bool, value Value) ! {
	if capability.deferred_promise != unsafe { nil } {
		mut state := capability.deferred_state
		if state == unsafe { nil } {
			mut owner := unsafe { &JSPromiseCapability(capability) }
			if owner.deferred_already_resolved { return }
			// Publish before reading then, which can expose and call either resolver.
			owner.deferred_already_resolved = true
		} else {
			if state.already_resolved { return }
			state.already_resolved = true
		}
		if rejects {
			mut target := capability.deferred_promise
			target.reject(mut vm, value)
		} else {
			resolve_builtin_promise_in(mut vm, capability.deferred_realm, capability.deferred_promise, value)!
		}
		return
	}
	call(mut vm, if rejects { capability.reject_ } else { capability.resolve_ }, js_undefined(), [value])!
}

struct PromiseReaction {
	handler &JobCallback = unsafe { nil }
	capability &JSPromiseCapability = unsafe { nil }
	rejects bool
}

struct PromiseReactionPair {
	fulfilled &JobCallback = unsafe { nil }
	rejected &JobCallback = unsafe { nil }
	capability &JSPromiseCapability = unsafe { nil }
}

@[inline]
fn (pair PromiseReactionPair) select(rejects bool) PromiseReaction {
	return PromiseReaction{
		handler: if rejects { pair.rejected } else { pair.fulfilled }
		capability: pair.capability
		rejects: rejects
	}
}

@[heap]
struct PromiseResolvingState {
mut:
	already_resolved bool
}

@[heap]
struct PromiseCapabilityExecutor {
mut:
	resolve Value
	reject Value
}

const promise_resolver_name = PropertyName.from_str('')

fn promise_species_getter(mut vm VM) !Value {
	return vm.this_value()
}

fn initialize_promise_intrinsics(mut vm VM, mut realm Realm) {
	mut prototype := Object.create(&realm, realm.object_prototype)
	realm.promise_prototype = prototype
	constructor := NativeFunction.create_constructor(mut vm, &realm, realm.function_prototype,
		fn (mut vm VM) !Value { return vm.throw_error(.type_error, 'Promise constructor requires new') },
		promise_constructor_construct, 1, PropertyName.from_str('Promise')).object
	realm.promise_constructor = constructor
	mut function := unsafe { constructor }
	function.define_direct_property(PropertyName.from_str('prototype'), Value.from_object(prototype), 0)
	prototype.define_direct_property(PropertyName.from_str('constructor'), Value.from_object(constructor), attribute_writable | attribute_configurable)
	prototype.define_direct_property(PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()), Value.from_string(vm.create_string_from_str('Promise')), attribute_configurable)
	function.define_native_accessor(mut vm, &realm, PropertyName.from_symbol(vm.well_known_symbol_species()), promise_species_getter, unsafe { nil }, attribute_configurable, realm.function_prototype)
	install_intrinsic_method(mut vm, &realm, mut function, 'all', 1, promise_constructor_all)
	install_intrinsic_method(mut vm, &realm, mut function, 'race', 1, promise_constructor_race)
	install_intrinsic_method(mut vm, &realm, mut function, 'allSettled', 1, promise_constructor_all_settled)
	install_intrinsic_method(mut vm, &realm, mut function, 'withResolvers', 0, promise_constructor_with_resolvers)
	install_intrinsic_method(mut vm, &realm, mut function, 'resolve', 1, fn (mut vm VM) !Value {
		return promise_resolve(mut vm, vm.this_value(), vm.argument(0))
	})
	install_intrinsic_method(mut vm, &realm, mut function, 'reject', 1, fn (mut vm VM) !Value {
		capability := new_promise_capability(mut vm, vm.this_value())!
		capability.settle(mut vm, true, vm.argument(0))!
		return capability.promise
	})
	install_intrinsic_method(mut vm, &realm, mut prototype, 'then', 2, promise_prototype_then)
	install_intrinsic_method(mut vm, &realm, mut prototype, 'finally', 1, promise_prototype_finally)
	install_intrinsic_method(mut vm, &realm, mut prototype, 'catch', 1, fn (mut vm VM) !Value {
		receiver := vm.this_value()
		key := if reuse_promise_property_reads { promise_then_key } else { PropertyName.from_str('then') }
		method := receiver.get_with_prototypes(mut vm, key, realm_primitive_prototypes())!
		return call(mut vm, method, receiver, [js_undefined(), vm.argument(0)])
	})
}

fn promise_constructor_construct(mut vm VM, new_target &Object) !&Object {
	executor := vm.argument(0)
	if !executor.is_function() { return vm.throw_error(.type_error, 'Promise executor must be callable') }
	prototype := get_prototype_from_constructor(mut vm, new_target, fn (realm &Realm) &Object { return realm.promise_prototype or { panic('Missing Promise prototype') } })!
	object, promise := create_builtin_promise(mut vm, prototype)
	resolve, reject := create_promise_resolving_functions(mut vm, promise)
	call(mut vm, executor, js_undefined(), [resolve, reject]) or {
		if !is_throw_completion(err) { return err }
		call(mut vm, reject, js_undefined(), [thrown_value(err)])!
	}
	return object
}

// NewPromiseCapability also accepts custom constructors whose result is not a
// builtin Promise. This is required by @@species and subclassing.
pub fn new_promise_capability(mut vm VM, constructor Value) !&JSPromiseCapability {
	if !constructor.is_constructor() { return vm.throw_error(.type_error, 'Promise capability requires a constructor') }
	if intrinsic := vm.realm().promise_constructor {
		if voidptr(constructor.as_object()) == voidptr(intrinsic) {
			if prototype := intrinsic.intrinsic_promise_prototype() {
				return new_intrinsic_promise_capability(mut vm, constructor, prototype)
			}
		}
	}
	mut state := &PromiseCapabilityExecutor{}
	executor := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype, fn [state] (mut vm VM) !Value {
		mut record := unsafe { &PromiseCapabilityExecutor(state) }
		return record.receive_resolvers(mut vm)
	}, 2, promise_resolver_name, none).object
	object := construct(mut vm, constructor, [Value.from_object(executor)], constructor.as_object())!
	return state.finish(mut vm, object)
}

// The ordinary builtin reads an own data prototype and invokes its executor
// synchronously. Custom constructors and prototype hooks use a fresh executor
// because they can keep the callback supplied to the constructor.
fn (object &Object) intrinsic_promise_prototype() ?&Object {
	if object.exotic_slots.proxy_object != none || object.exotic_object_slots().host_properties != none
		|| object.exotic_object_slots().legacy_platform_object != none {
		return none
	}
	index := object.find_own_property(function_prototype_key)
	if index < 0 { return none }
	value := object.stored_own_value(index)
	if !value.is_object() { return none }
	implementation := object.constructor() or { return none }
	if implementation is NativeFunction
		&& voidptr(implementation.construct_behaviour) == voidptr(promise_constructor_construct) {
		return value.as_object()
	}
	return none
}

fn new_intrinsic_promise_capability(mut vm VM, constructor Value, own_prototype &Object) !&JSPromiseCapability {
	if !eager_promise_resolving_functions {
		// The guard already fetched the own data property from the live
		// constructor. No author code ran between that lookup and this use.
		prototype := if reuse_promise_property_reads {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.reused_promise_prototype_reads++ }
			}
			own_prototype
		} else {
			get_prototype_from_constructor(mut vm, constructor.as_object(), fn (realm &Realm) &Object { return realm.promise_prototype or { panic('Missing Promise prototype') } })!
		}
		object, promise := create_builtin_promise(mut vm, prototype)
		state := if defer_promise_resolution_state {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.inline_promise_resolution_states++ }
			}
			unsafe { &PromiseResolvingState(nil) }
		} else {
			&PromiseResolvingState{}
		}
		return &JSPromiseCapability{
			promise:          Value.from_object(object)
			deferred_promise: promise
			deferred_state:   state
			deferred_realm:   vm.realm()
		}
	}
	mut realm := unsafe { &Realm(vm.realm()) }
	executor := realm.promise_capability_executor or {
		persistent := platform.enter_persistent()
		function := NativeFunction.create(mut vm, realm, realm.function_prototype, fn (mut vm VM) !Value {
			return vm.intrinsic_promise_capability.receive_resolvers(mut vm)
		}, 2, promise_resolver_name, none).object
		realm.promise_capability_executor = function
		platform.leave_persistent(persistent)
		function
	}
	previous := vm.intrinsic_promise_capability
	vm.intrinsic_promise_capability = PromiseCapabilityExecutor{}
	defer { vm.intrinsic_promise_capability = previous }
	object := construct(mut vm, constructor, [Value.from_object(executor)], constructor.as_object())!
	return vm.intrinsic_promise_capability.finish(mut vm, object)
}

fn (mut state PromiseCapabilityExecutor) receive_resolvers(mut vm VM) !Value {
	if !state.resolve.is_undefined() || !state.reject.is_undefined() {
		return vm.throw_error(.type_error, 'Promise capability executor called twice')
	}
	state.resolve, state.reject = vm.argument(0), vm.argument(1)
	return js_undefined()
}

fn (state &PromiseCapabilityExecutor) finish(mut vm VM, object &Object) !&JSPromiseCapability {
	if !state.resolve.is_function() || !state.reject.is_function() { return vm.throw_error(.type_error, 'Promise resolving functions must be callable') }
	return JSPromiseCapability.new(Value.from_object(object), state.resolve, state.reject)
}

@[heap]
struct BuiltinPromiseStorage {
mut:
	object Object
	slots ObjectExoticSlots
	promise Promise
}

fn create_builtin_promise(mut vm VM, prototype &Object) (&Object, &Promise) {
	if pack_promise_records {
		// Keep the Object at the base address used by JavaScript Values.
		// Resolvers may keep only the interior Promise pointer alive.
		bytes := object_allocation_size(int(sizeof(BuiltinPromiseStorage)))
		mut storage := unsafe { &BuiltinPromiseStorage(vcalloc(bytes)) }
		mut object := &storage.object
		object.initialize(vm.realm(), prototype)
		object.function_slots = empty_function_slots
		object.class_name = 'Promise'
		object.exotic_slots = &storage.slots
		mut promise := &storage.promise
		promise.object = object
		promise.owner_vm = &vm
		promise.additional_reactions = []PromiseReactionPair{}
		storage.slots = ObjectExoticSlots{promise_record: promise}
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.packed_promise_records++ }
		}
		return object, promise
	}
	mut object := Object.create(vm.realm(), prototype)
	object.class_name = 'Promise'
	mut promise := Promise.create(vm.realm())
	promise.object = object
	promise.owner_vm = &vm
	object.mut_exotic_slots().promise_record = promise
	return object, promise
}

fn create_promise_resolving_functions(mut vm VM, promise &Promise) (Value, Value) {
	return create_promise_resolving_functions_in(mut vm, vm.realm(), promise, &PromiseResolvingState{})
}

fn create_promise_resolving_functions_in(mut vm VM, realm &Realm, promise &Promise, state &PromiseResolvingState) (Value, Value) {
	resolve := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [promise, state] (mut vm VM) !Value {
		mut record := unsafe { &PromiseResolvingState(state) }
		if record.already_resolved { return js_undefined() }
		record.already_resolved = true
		resolve_builtin_promise(mut vm, promise, vm.argument(0))!
		return js_undefined()
	}, 1, promise_resolver_name, none).object
	reject := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [promise, state] (mut vm VM) !Value {
		mut record := unsafe { &PromiseResolvingState(state) }
		if record.already_resolved { return js_undefined() }
		record.already_resolved = true
		mut target := unsafe { &Promise(promise) }
		target.reject(mut vm, vm.argument(0))
		return js_undefined()
	}, 1, promise_resolver_name, none).object
	return Value.from_object(resolve), Value.from_object(reject)
}

fn resolve_builtin_promise(mut vm VM, promise &Promise, value Value) ! {
	resolve_builtin_promise_in(mut vm, vm.realm(), promise, value)!
}

// The realm is the resolving function's [[Realm]], current while it runs.
fn resolve_builtin_promise_in(mut vm VM, realm &Realm, promise &Promise, value Value) ! {
	mut target := unsafe { &Promise(promise) }
	if object := promise.object {
		if value.is_object() && voidptr(value.as_object()) == voidptr(object) {
			target.reject(mut vm, Value.from_object(create_error(mut vm, realm, .type_error, utf16_string('Cannot resolve promise with itself'))))
			return
		}
	}
	if !value.is_object() { target.fulfill(value); return }
	key := if reuse_promise_property_reads { promise_then_key } else { PropertyName.from_str('then') }
	then := value.as_object().get(mut vm, key) or {
		if !is_throw_completion(err) { return err }
		target.reject(mut vm, thrown_value(err))
		return
	}
	if !then.is_function() { target.fulfill(value); return }
	if vm.host_link_traced_promise != unsafe { nil } {
		if source := value.as_object().exotic_object_slots().promise_record {
			vm.link_traced_promise(source, mut target, .adoption_target)
		}
	}
	callback := vm.host_make_job_callback(then.as_function())
	owner := &vm
	job := fn [owner, promise, value, callback] () !Value {
		mut vm := unsafe { &VM(owner) }
		vm.consume_execution_budget()!
		resolve, reject := create_promise_resolving_functions(mut vm, promise)
		mut function := unsafe { &JobCallback(callback) }
		vm.host_call_job_callback(mut function, value, [resolve, reject]) or {
			if !is_throw_completion(err) { return err }
			call(mut vm, reject, js_undefined(), [thrown_value(err)])!
		}
		return js_undefined()
	}
	vm.host_enqueue_promise_job(job, then.as_function().realm())
}

pub fn promise_resolve(mut vm VM, constructor Value, value Value) !Value {
	if !constructor.is_object() { return vm.throw_error(.type_error, 'Promise resolve requires an object constructor') }
	if value.is_object() {
		if value.as_object().exotic_object_slots().promise_record != none {
			key := if reuse_promise_property_reads { function_constructor_key } else { PropertyName.from_str('constructor') }
			actual := value.as_object().get(mut vm, key)!
			if is_strictly_equal(actual, constructor) { return value }
		}
	}
	capability := new_promise_capability(mut vm, constructor)!
	capability.settle(mut vm, false, value)!
	return capability.promise
}

fn promise_prototype_then(mut vm VM) !Value {
	value := vm.this_value()
	if !value.is_object() { return vm.throw_error(.type_error, 'Promise then requires a Promise receiver') }
	mut promise := value.as_object().exotic_object_slots().promise_record or { return vm.throw_error(.type_error, 'Promise then requires a Promise receiver') }
	constructor := promise_species_constructor(mut vm, value.as_object())!
	capability := new_promise_capability(mut vm, Value.from_object(constructor))!
	fulfilled, rejected := vm.argument(0), vm.argument(1)
	perform_promise_then(mut vm, mut promise, fulfilled, rejected, capability)
	return capability.promise
}

// Engine services use PerformPromiseThen without creating a result promise or
// consulting author-visible then/constructor/@@species properties.
pub fn observe_promise_settlement(mut vm VM, value Value, fulfilled Value, rejected Value) ! {
	if !value.is_object() { return vm.throw_error(.type_error, 'Promise observation requires a Promise') }
	mut promise := value.as_object().exotic_object_slots().promise_record or { return vm.throw_error(.type_error, 'Promise observation requires a Promise') }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	perform_promise_then(mut vm, mut promise, fulfilled, rejected, unsafe { nil })
}

// Observe a module's internal loading or evaluation promise.
pub fn observe_module_promise(mut vm VM, promise &Promise, fulfilled Value, rejected Value) {
	mut record := unsafe { &Promise(promise) }
	record.owner_vm = &vm
	perform_promise_then(mut vm, mut record, fulfilled, rejected, unsafe { nil })
}

@[inline]
fn promise_reaction_pair(mut vm VM, fulfilled Value, rejected Value, capability &JSPromiseCapability) PromiseReactionPair {
	on_fulfilled := if fulfilled.is_function() { vm.host_make_job_callback(fulfilled.as_function()) } else { unsafe { nil } }
	on_rejected := if rejected.is_function() { vm.host_make_job_callback(rejected.as_function()) } else { unsafe { nil } }
	return PromiseReactionPair{fulfilled: on_fulfilled, rejected: on_rejected, capability: capability}
}

// PerformPromiseThen permits an absent result capability for await's internal
// reactions. It never reads user-replaced then or @@species properties.
fn perform_promise_then(mut vm VM, mut promise Promise, fulfilled Value, rejected Value, capability &JSPromiseCapability) {
	if promise.reaction_trace_id != 0 { vm.link_traced_capability(&promise, capability, .then_result) }
	pair := promise_reaction_pair(mut vm, fulfilled, rejected, capability)
	match promise.state {
		.pending { promise.append_pending_reaction(mut vm, pair) }
		.fulfilled { enqueue_promise_reaction(mut vm, pair.select(false), promise.result, &promise) }
		.rejected {
			if !promise.is_handled { vm.host_promise_rejection_tracker(mut promise, .handle) }
			enqueue_promise_reaction(mut vm, pair.select(true), promise.result, &promise)
		}
	}
	promise.set_is_handled()
}

fn enqueue_promise_reaction(mut vm VM, reaction PromiseReaction, value Value, source &Promise) {
	trace_id := if source != unsafe { nil } { source.reaction_trace_id } else { u32(0) }
	if trace_id != 0 { vm.link_traced_capability(source, reaction.capability, .then_result) }
	owner := &vm
	realm := if reaction.handler != unsafe { nil } { reaction.handler.callback.realm() } else { none }
	if trace_id != 0 && reaction.handler != unsafe { nil } && vm.host_trace_promise_reaction != unsafe { nil } {
		vm.promise_reaction_trace_jobs++
		trace := PromiseReactionTraceJob{promise_id: trace_id, job_id: vm.promise_reaction_trace_jobs}
		trace.emit(vm, reaction.rejects, .enqueued)
		job := fn [owner, reaction, value, trace] () !Value {
			mut vm := unsafe { &VM(owner) }
			return run_promise_reaction(mut vm, reaction, value, trace)
		}
		vm.host_enqueue_promise_job(job, realm)
		return
	}
	job := fn [owner, reaction, value] () !Value {
		mut vm := unsafe { &VM(owner) }
		return run_promise_reaction(mut vm, reaction, value, PromiseReactionTraceJob{})
	}
	vm.host_enqueue_promise_job(job, realm)
}

fn run_promise_reaction(mut vm VM, reaction PromiseReaction, value Value, trace PromiseReactionTraceJob) !Value {
	vm.consume_execution_budget() or {
		trace.emit(vm, reaction.rejects, .interrupted)
		return err
	}
	mut result := value
	mut rejects := reaction.rejects
	if reaction.handler != unsafe { nil } {
		mut function := unsafe { &JobCallback(reaction.handler) }
		trace.emit(vm, reaction.rejects, .started)
		if returned := vm.host_call_job_callback(mut function, js_undefined(), [value]) {
			trace.emit(vm, reaction.rejects, .returned)
			result = returned
			rejects = false
		} else {
			if !is_throw_completion(err) {
				trace.emit(vm, reaction.rejects, .interrupted)
				return err
			}
			trace.emit(vm, reaction.rejects, .threw)
			result = thrown_value(err)
			rejects = true
		}
	}
	if reaction.capability != unsafe { nil } {
		reaction.capability.settle(mut vm, rejects, result)!
	}
	return js_undefined()
}
