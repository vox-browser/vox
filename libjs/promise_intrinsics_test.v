// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform
import rand

@[heap]
struct PromiseRejectionLog {
mut:
	operations []RejectionOperation
}

fn promise_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'promise.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100000}) or { return error(promise_test_error(err)) }
}

fn promise_test_error(err IError) string {
	if is_throw_completion(err) {
		value := thrown_value(err)
		if value.is_object() { return value.as_object().error_message() or { err.msg() } }
	}
	return err.msg()
}

fn test_promise_constructor_executor_is_synchronous_and_resolves_only_once() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, 'var order="",result=0,p=new Promise(function(resolve,reject){order+="e";resolve(42);reject(7);throw 8});p.then(function(x){order+="t";result=x});order+="s"')!
	assert promise_eval(mut vm, 'order==="est"&&result===42&&p instanceof Promise&&Object.prototype.toString.call(p)==="[object Promise]"&&Promise.length===1&&Promise.prototype.then.length===2')!.as_bool()
	for source in ['Promise(function(){})', 'new Promise(1)', 'Promise.prototype.then.call({})', 'Promise.resolve.call(null,1)'] {
		assert promise_eval(mut vm, 'var caught=false;try{'+source+'}catch(e){caught=e instanceof TypeError};caught')!.as_bool()
	}
}

fn test_promise_reactions_are_fifo_jobs_and_chained_values_and_throws_propagate() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, 'var order="",answer=0,reason=0;Promise.resolve().then(function(){order+="a";Promise.resolve().then(function(){order+="c"})});Promise.resolve().then(function(){order+="b"});order+="s";Promise.resolve(40).then(function(x){return x+2}).then(function(x){answer=x;throw 7}).catch(function(x){reason=x})')!
	assert promise_eval(mut vm, 'order==="sabc"&&answer===42&&reason===7')!.as_bool()
	promise_eval(mut vm, 'var identity=0,rejection=0;Promise.resolve(42).then(null).then(function(x){identity=x});Promise.reject(7).then(1).catch(function(x){rejection=x})')!
	assert promise_eval(mut vm, 'identity===42&&rejection===7')!.as_bool()
}

fn test_pending_promise_retains_inline_reaction_without_handlers_or_capability() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	_, mut promise := create_builtin_promise(mut vm, vm.realm().promise_prototype?)
	perform_promise_then(mut vm, mut promise, js_undefined(), js_undefined(), unsafe { nil })
	assert promise.has_first_reaction && promise.additional_reactions.len == 0
	perform_promise_then(mut vm, mut promise, js_undefined(), js_undefined(), unsafe { nil })
	assert promise.additional_reactions.len == 1
	promise.fulfill(Value.from_i32(1))
	assert !promise.has_first_reaction && promise.additional_reactions.len == 0
	assert vm.promise_job_count() == 2
	vm.run_queued_promise_jobs()
	assert vm.take_promise_job_errors().len == 0
	assert vm.diagnose_native_code(false)!.inline_promise_reaction_pairs == 1
}

fn test_builtin_promise_storage_retains_live_slots_and_own_properties() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	prototype := vm.realm().promise_prototype?
	mut object, promise := create_builtin_promise(mut vm, prototype)
	assert voidptr(promise.object?) == voidptr(object)
	assert voidptr(object.exotic_slots.promise_record?) == voidptr(promise)
	assert voidptr(object.prototype?) == voidptr(prototype)
	assert !Value.from_object(object).is_function()
	object.define_direct_property(PropertyName.from_str('marker'), Value.from_i32(42), attribute_writable)
	assert object.get(mut vm, PropertyName.from_str('marker'))!.as_i32() == 42
	activity := vm.diagnose_native_code(false)!
	assert activity.packed_promise_records == if pack_promise_records { u64(1) } else { u64(0) }
}

fn test_promise_resolver_keeps_pending_reactions_live_across_collection() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, '
		var resolve, answer = 0;
		(function () {
			const pending = new Promise(r => { resolve = r; });
			pending.then(value => { answer = value + 1; });
		})();
		void 0;
	')!
	platform.js_heap_collect()
	promise_eval(mut vm, 'resolve(41); resolve(5);')!
	assert promise_eval(mut vm, 'answer')!.as_i32() == 42
	assert vm.promise_job_count() == 0
}

fn test_pending_promise_pairs_select_handlers_in_registration_order() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, '
		var resolve, reject, seen = [];
		var fulfills = new Promise(r => { resolve = r; });
		var rejects = new Promise((_, r) => { reject = r; });
		fulfills.then(x => seen.push("first " + x), () => seen.push("unexpected"));
		rejects.then(() => seen.push("unexpected"), x => seen.push("second " + x));
		fulfills.then(null).then(x => seen.push("fifth " + x));
		rejects.then(null).catch(x => seen.push("sixth " + x));
		fulfills.then(x => seen.push("third " + x), () => seen.push("unexpected"));
		rejects.then(() => seen.push("unexpected"), x => seen.push("fourth " + x));
		resolve(1); reject(2);
	')!
	assert promise_eval(mut vm, 'seen.join(",")')!.as_string().str() == 'first 1,third 1,second 2,fourth 2,fifth 1,sixth 2'
}

fn test_promise_thenable_getter_is_synchronous_but_call_and_handlers_are_jobs() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, 'var order="",answer=0,identity=false,o={get then(){order+="g";return function(resolve,reject){order+="t";identity=this===o;resolve(42);reject(7);throw 8}}};Promise.resolve(o).then(function(x){order+="r";answer=x});order+="s"')!
	assert promise_eval(mut vm, 'order==="gstr"&&answer===42&&identity')!.as_bool()
	promise_eval(mut vm, 'var token={},reason;Promise.resolve({get then(){throw token}}).catch(function(x){reason=x})')!
	assert promise_eval(mut vm, 'reason===token')!.as_bool()
}

fn test_promise_function_objects_keep_receivers_and_restore_call_frames() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	promise_eval(mut vm, '
		var token = {}, receiver = {base: 40}, seen = 0, reason, asyncValue;
		var thenable = {
			then(resolve) {
				if (this !== thenable || new.target !== undefined) throw "thenable receiver";
				resolve(1);
			}
		};
		function save(prefix, value) {
			"use strict";
			if (new.target !== undefined) throw "call expected";
			seen = this.base + prefix + value;
			throw token;
		}
		Promise.resolve(thenable).then(save.bind(receiver, 1)).catch(value => reason = value);
		Promise.resolve(41).then(async value => { asyncValue = value + 1; });
	')!
	assert promise_eval(mut vm, 'seen === 42 && reason === token && asyncValue === 42')!.as_bool()
	assert vm.execution_context_stack().len == 1
	assert vm.interpreter_stack().depth() == 0
	assert vm.take_promise_job_errors().len == 0
	activity := vm.diagnose_native_code(false)!
	assert activity.ordinary_interface_body_entries == if specialize_ordinary_interface_calls
		&& specialize_ordinary_function_calls { u64(3) } else { u64(0) }
}

fn test_promise_self_resolution_rejects_and_adoption_reuses_intrinsic_identity() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, 'var resolve,p=new Promise(function(r){resolve=r}),selfError=false;resolve(p);p.catch(function(e){selfError=e instanceof TypeError});var original=Promise.resolve(42),answer=0;new Promise(function(r){r(original)}).then(function(x){answer=x})')!
	assert promise_eval(mut vm, 'selfError&&answer===42&&Promise.resolve(original)===original')!.as_bool()
}

fn test_promise_subclasses_and_custom_species_use_generic_capabilities() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	promise_eval(mut vm, 'class P extends Promise{}var p=P.resolve(42),q=p.then(function(x){return x+1}),answer=0;q.then(function(x){answer=x})')!
	assert promise_eval(mut vm, 'p instanceof P&&q instanceof P&&answer===43&&P.resolve(p)===p')!.as_bool()
	promise_eval(mut vm, 'var settled=0,receiver=0;function Custom(executor){executor(function(v){settled=v},function(e){settled=-1});this.custom=true}var p=Promise.resolve(42);p.constructor={};p.constructor[Symbol.species]=Custom;var q=p.then(function(x){return x+1})')!
	assert promise_eval(mut vm, 'q.custom&&settled===43')!.as_bool()
	assert promise_eval(mut vm, 'var called=false,o={then:function(a,b){called=a===undefined;return b(42)}};Promise.prototype.catch.call(o,function(x){return x+1})===43&&called')!.as_bool()
}

fn test_native_promise_capability_can_settle_outside_bytecode_and_drain_jobs() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	capability := new_promise_capability(mut vm, Value.from_object(vm.realm().promise_constructor_record())) or { panic(promise_test_error(err)) }
	mut global := vm.global_object()
	global.define_direct_property(PropertyName.from_str('external'), capability.promise, attribute_configurable)
	promise_eval(mut vm, 'var answer=0;external.then(function(x){answer=x})')!
	capability.settle(mut vm, false, Value.from_i32(42))!
	assert vm.promise_job_count() == 1
	vm.run_queued_promise_jobs()
	assert promise_eval(mut vm, 'answer')!.as_double() == 42
}

fn test_intrinsic_promise_capabilities_reuse_the_executor_and_keep_resolvers_independent() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	constructor := Value.from_object(realm.promise_constructor_record())
	first := new_promise_capability(mut vm, constructor)!
	second := new_promise_capability(mut vm, constructor)!
	if eager_promise_resolving_functions {
		executor := realm.promise_capability_executor?
		third := new_promise_capability(mut vm, constructor)!
		assert voidptr(realm.promise_capability_executor?) == voidptr(executor)
		assert !third.resolve_.is_undefined()
	} else {
		// The intrinsic path builds no executor or resolving functions.
		assert realm.promise_capability_executor == none
		assert first.resolve_.is_undefined() && second.reject_.is_undefined()
	}
	assert voidptr(first.resolve_function(mut vm).as_object()) != voidptr(second.resolve_function(mut vm).as_object())
	assert voidptr(first.resolve_function(mut vm).as_object()) == voidptr(first.resolve_function(mut vm).as_object())
	assert vm.intrinsic_promise_capability.resolve.is_undefined()
	assert vm.intrinsic_promise_capability.reject.is_undefined()
	call(mut vm, second.reject_function(mut vm), js_undefined(), [Value.from_i32(7)])!
	call(mut vm, first.resolve_function(mut vm), js_undefined(), [Value.from_i32(42)])!
	first_record := first.promise.as_object().exotic_object_slots().promise_record?
	second_record := second.promise.as_object().exotic_object_slots().promise_record?
	assert first_record.state == .fulfilled && first_record.result.as_i32() == 42
	assert second_record.state == .rejected && second_record.result.as_i32() == 7
	assert vm.interpreter_stack().depth() == 0 && vm.execution_context_stack().len == 1
}

fn test_deferred_resolving_functions_share_already_resolved_with_settle() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	constructor := Value.from_object(vm.realm().promise_constructor_record())
	// settle() first: later materialized functions see [[AlreadyResolved]].
	first := new_promise_capability(mut vm, constructor)!
	first.settle(mut vm, false, Value.from_i32(1))!
	call(mut vm, first.reject_function(mut vm), js_undefined(), [Value.from_i32(2)])!
	first_record := first.promise.as_object().exotic_object_slots().promise_record?
	assert first_record.state == .fulfilled && first_record.result.as_i32() == 1
	// Functions first: settle() must not win afterwards.
	second := new_promise_capability(mut vm, constructor)!
	call(mut vm, second.reject_function(mut vm), js_undefined(), [Value.from_i32(3)])!
	second.settle(mut vm, false, Value.from_i32(4))!
	second_record := second.promise.as_object().exotic_object_slots().promise_record?
	assert second_record.state == .rejected && second_record.result.as_i32() == 3
	// Self resolution rejects with a TypeError; thenables resolve through a job.
	third := new_promise_capability(mut vm, constructor)!
	third.settle(mut vm, false, third.promise)!
	third_record := third.promise.as_object().exotic_object_slots().promise_record?
	assert third_record.state == .rejected && third_record.result.as_object().class_name.contains('Error')
	fourth := new_promise_capability(mut vm, constructor)!
	fourth.settle(mut vm, false, first.promise)!
	fourth_record := fourth.promise.as_object().exotic_object_slots().promise_record?
	assert fourth_record.state == .pending
	vm.run_queued_promise_jobs()
	assert fourth_record.state == .fulfilled && fourth_record.result.as_i32() == 1
}

fn test_then_getter_can_materialize_resolvers_during_settlement() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	capability := new_promise_capability(mut vm, Value.from_object(vm.realm().promise_constructor_record()))!
	record := capability.promise.as_object().exotic_object_slots().promise_record?
	if defer_promise_resolution_state && !eager_promise_resolving_functions {
		assert capability.deferred_state == unsafe { nil }
	}
	mut thenable := Object.create(vm.realm(), vm.realm().object_prototype)
	getter := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn [capability, record] (mut vm VM) !Value {
			assert record.state == .pending
			reject := capability.reject_function(mut vm)
			call(mut vm, reject, js_undefined(), [Value.from_i32(42)])!
			assert record.state == .pending
			return js_undefined()
		}, 0, PropertyName.from_str('get then'), none).object
	thenable.define_direct_accessor(promise_then_key, getter, none, 0)
	value := Value.from_object(thenable)
	capability.settle(mut vm, false, value)!
	assert record.state == .fulfilled && same_value(record.result, value)
	if !eager_promise_resolving_functions {
		assert capability.deferred_state != unsafe { nil }
		assert capability.deferred_state.already_resolved
	}
}

fn test_host_installed_promise_prototype_getter_uses_the_generic_executor() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	mut constructor := realm.promise_constructor_record()
	prototype := realm.promise_prototype?
	getter := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [prototype] (mut vm VM) !Value {
		return Value.from_object(prototype)
	}, 0, promise_resolver_name, none).object
	constructor.define_direct_accessor(function_prototype_key, getter, none, 0)
	capability := new_promise_capability(mut vm, Value.from_object(constructor))!
	assert realm.promise_capability_executor == none
	assert voidptr(capability.promise.as_object().internal_get_prototype_of()?) == voidptr(prototype)
}

fn test_intrinsic_promise_capability_uses_the_live_data_prototype() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	realm := vm.realm()
	mut constructor := realm.promise_constructor_record()
	original := realm.promise_prototype?
	first := new_promise_capability(mut vm, Value.from_object(constructor))!
	replacement := Object.create(realm, original)
	constructor.define_direct_property(function_prototype_key, Value.from_object(replacement), 0)
	second := new_promise_capability(mut vm, Value.from_object(constructor))!
	assert voidptr(first.promise.as_object().internal_get_prototype_of()?) == voidptr(original)
	assert voidptr(second.promise.as_object().internal_get_prototype_of()?) == voidptr(replacement)
	activity := vm.diagnose_native_code(false)!
	assert activity.reused_promise_prototype_reads == if reuse_promise_property_reads && !eager_promise_resolving_functions { u64(2) } else { u64(0) }
}

fn test_external_promise_checkpoint_finishes_each_reaction_before_the_next_job() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	capability := new_promise_capability(mut vm, Value.from_object(vm.realm().promise_constructor_record()))!
	mut global := vm.global_object()
	global.define_direct_property(PropertyName.from_str('external'), capability.promise, attribute_configurable)
	promise_eval(mut vm, 'var order="";external.then(function(){order+="a";return{get then(){order+="g"}}});external.then(function(){order+="b"})')!
	capability.settle(mut vm, false, js_undefined())!
	vm.run_queued_promise_jobs()
	assert promise_eval(mut vm, 'order')!.as_string().str() == 'agb'
	assert vm.native_code_cache_is_idle()
}

fn test_promise_species_reads_observe_replaced_accessors_and_proxy_constructors() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	assert promise_eval(mut vm, 'var p=Promise.resolve(3), key=Symbol.species;
		var saved=Object.getOwnPropertyDescriptor(Promise,key), seen="";
		var first=p.then();
		function Custom(exec){exec(()=>{},()=>{});this.custom=true}
		Object.defineProperty(Promise,key,{configurable:true,get(){
			if(this!==Promise)throw "wrong receiver";seen+="s";return Custom
		}});
		var custom=p.then();
		Object.defineProperty(Promise,key,saved);
		Object.defineProperty(p,"constructor",{configurable:true,value:new Proxy(Promise,{
			get(target,key,receiver){if(key===Symbol.species)seen+="p";
				return Reflect.get(target,key,receiver)}
		})});
		var proxied=p.then();
		delete p.constructor;
		var last=p.finally(null);
		first instanceof Promise&&custom.custom&&proxied instanceof Promise&&
			last instanceof Promise&&seen==="sp"')!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.direct_promise_species_reads == if direct_promise_species_reads && use_direct_property_reads()
		&& use_direct_accessor_dispatch() {
		u64(3)
	} else {
		u64(0)
	}
}

fn test_promise_species_keeps_the_getter_frame_limit() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	value := promise_resolve(mut vm, Value.from_object(vm.realm().promise_constructor_record()), js_undefined())!
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_
	defer { stack.limit = limit }
	if _ := promise_species_constructor(mut vm, value.as_object()) {
		assert false, 'the species getter exceeded the interpreter stack limit'
	} else {
		assert thrown_value(err).as_object().error_kind()? == .internal_error
	}
}

fn test_promise_rejection_tracker_observes_reject_then_handle_once() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	log := &PromiseRejectionLog{}
	vm.host_promise_rejection_tracker = fn [log] (mut _ Promise, operation RejectionOperation) {
		mut record := unsafe { &PromiseRejectionLog(log) }
		record.operations << operation
	}
	promise_eval(mut vm, 'var p=Promise.reject(42);p.catch(function(){});p.catch(function(){})')!
	assert log.operations == [.reject, .handle]
}

fn test_promise_reaction_scripts_reuse_native_code_in_a_fresh_vm_without_compiler() {
	directory := os.join_path(os.temp_dir(), 'vox-promise-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' })!
		vm.diagnose_native_code(true)!
		promise_eval(mut vm, 'var answer=0;Promise.resolve(40).then(function(x){return x+2}).then(function(x){answer=x})')!
		assert vm.global_object().get(mut vm, PropertyName.from_str('answer'))!.as_double() == 42
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		if visit == 1 { assert stats.cache_hits == 3 && stats.compiler_invocations == 0 && activity.entries >= 3 }
		vm.close_native_code()!
	}
}
