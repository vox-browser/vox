// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const direct_primitive_await = os.getenv('VOX_LIBJS_DIRECT_PRIMITIVE_AWAIT') != '0'

// AsyncFunctionStart/Await, using this port's instruction-index execution
// contexts. Suspended frames live outside the bounded interpreter stack and
// rejoin it with the saved scopes after a stack space check.
@[heap]
struct AsyncExecution {
	capability &JSPromiseCapability
	realm &Realm
	limits ExecutionLimits
mut:
	context ?&ExecutionContext
	fulfilled Value
	rejected Value
	done bool
}

fn execution_error_value(mut vm VM, realm &Realm, err IError) Value {
	if is_throw_completion(err) { return thrown_value(err) }
	return Value.from_object(create_error(mut vm, realm, .internal_error, utf16_string(err.msg())))
}

fn (mut generator BytecodeGenerator) emit_await(value Operand) Operand {
	generator.emit(Instruction{op: .await_value, lhs: value})
	result := generator.temporary()
	generator.emit(Instruction{op: .resume_async, dst: result})
	return result
}

fn (mut function ECMAScriptFunction) call_async(mut vm VM, this_value Value, arguments []Value) !Value {
	capability := new_promise_capability(mut vm, Value.from_object(function.realm_.promise_constructor_record()))!
	mut execution := &AsyncExecution{capability: capability, realm: function.realm_}
	returned := function.call_body(mut vm, this_value, arguments, js_undefined(), none, execution) or {
		if !is_throw_completion(err) { return err }
		execution.complete(mut vm, thrown_value(err), true)!
		return capability.promise
	}
	if !returned.is_special_empty_value() { execution.complete(mut vm, returned, false)! }
	return capability.promise
}

fn (mut execution AsyncExecution) complete(mut vm VM, value Value, rejected bool) ! {
	if execution.done { return }
	execution.done = true
	execution.context = none
	execution.capability.settle(mut vm, rejected, value)!
}

fn (mut execution AsyncExecution) suspend(mut vm VM, mut frame ExecutionContext, value Value) ! {
	constructor := execution.realm.promise_constructor_record()
	mut direct := false
	if direct_primitive_await && !value.is_object() && !value.is_special_empty_value()
		&& !eager_promise_resolving_functions && reuse_promise_property_reads
		&& vm.host_link_traced_promise == unsafe { nil } && vm.host_trace_promise_reaction == unsafe { nil } {
		if intrinsic := vm.realm().promise_constructor {
			direct = voidptr(intrinsic) == voidptr(constructor) && constructor.intrinsic_promise_prototype() != none
		}
	}
	mut promise := unsafe { &Promise(nil) }
	if !direct {
		promise_value := promise_resolve(mut vm, Value.from_object(constructor), value)!
		promise = promise_value.as_object().exotic_object_slots().promise_record or { return error('Await PromiseResolve did not produce a Promise') }
		if vm.host_link_traced_promise != unsafe { nil } {
			vm.link_traced_capability(promise, execution.capability, .async_result)
			PromiseReactionTraceJob{promise_id: execution.capability.trace_id()}.emit(vm, false, .async_suspended)
		}
	}
	frame.frame_initialized = true
	frame.yield_is_await = true
	mut saved := frame.copy()
	if mut tier := vm.native_tier {
		if tier.diagnostics && frame.uses_bulk_copy() {
			tier.activity.bulk_async_snapshots++
			tier.activity.bulk_async_snapshot_values += u64(saved.values.len)
		}
	}
	saved.program_counter = frame.program_counter + 1
	execution.context = saved
	if execution.fulfilled.is_undefined() {
		owner := &execution
		execution.fulfilled = Value.from_object(NativeFunction.create(mut vm, execution.realm, execution.realm.function_prototype, fn [owner] (mut vm VM) !Value {
			mut execution := unsafe { &AsyncExecution(owner) }
			return execution.resume(mut vm, vm.argument(0), false)
		}, 1, PropertyName.from_str(''), none).object)
		execution.rejected = Value.from_object(NativeFunction.create(mut vm, execution.realm, execution.realm.function_prototype, fn [owner] (mut vm VM) !Value {
			mut execution := unsafe { &AsyncExecution(owner) }
			return execution.resume(mut vm, vm.argument(0), true)
		}, 1, PropertyName.from_str(''), none).object)
	}
	if direct {
		// Intrinsic PromiseResolve would synchronously fulfill a private wrapper.
		// Queue its fulfillment through the same host callbacks and job budget.
		pair := promise_reaction_pair(mut vm, execution.fulfilled, execution.rejected, unsafe { nil })
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.primitive_await_direct_jobs++ }
		}
		enqueue_promise_reaction(mut vm, pair.select(false), value, unsafe { nil })
	} else {
		perform_promise_then(mut vm, mut promise, execution.fulfilled, execution.rejected, unsafe { nil })
	}
}

fn (mut execution AsyncExecution) resume(mut vm VM, value Value, rejected bool) !Value {
	if execution.done { return js_undefined() }
	if vm.host_link_traced_promise != unsafe { nil } {
		PromiseReactionTraceJob{promise_id: execution.capability.trace_id()}.emit(vm, rejected, .async_resumed)
	}
	returned := execution.resume_body(mut vm, value, rejected) or {
		execution.complete(mut vm, execution_error_value(mut vm, execution.realm, err), true)!
		return js_undefined()
	}
	if !returned.is_special_empty_value() { execution.complete(mut vm, returned, false)! }
	return js_undefined()
}

fn (mut execution AsyncExecution) resume_body(mut vm VM, value Value, rejected bool) !Value {
	mut frame := execution.context or { return error('Async continuation has no suspended frame') }
	executable := frame.executable or { return error('Async continuation has no executable') }
	mut stack := vm.interpreter_stack()
	mark := stack.top()
	if !stack.attach_suspended_frame(mut frame, executable) {
		return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
	}
	defer { stack.deallocate(mark) }
	frame.async_resuming = true
	frame.yield_is_await = false
	frame.async_resume_value = value
	frame.async_resume_rejected = rejected
	execution.context = none
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_current_context() }
	returned := vm.run_executable(mut frame, executable, frame.program_counter, execution.limits)!
	return if frame.yield_is_await { js_special_empty_value() } else { returned }
}
