// SPDX-License-Identifier: BSD-2-Clause
module libjs

@[heap]
struct AsyncGeneratorRequest {
	value Value
	kind GeneratorResumeKind
	capability &JSPromiseCapability
mut:
	next ?&AsyncGeneratorRequest
}

struct AsyncGeneratorAwaitResult {
	value Value
	rejected bool
}

@[heap]
struct AsyncGeneratorQueue {
mut:
	head ?&AsyncGeneratorRequest
	tail ?&AsyncGeneratorRequest
	promise Value
	fulfilled Value
	rejected Value
	draining bool
}

fn (mut queue AsyncGeneratorQueue) enqueue(request &AsyncGeneratorRequest) {
	if mut tail := queue.tail {
		tail.next = request
	} else {
		queue.head = request
	}
	queue.tail = request
}

// Runtime/AsyncGeneratorPrototype.cpp. These methods always return an
// intrinsic promise, including when receiver validation fails.
fn async_generator_request(mut vm VM, kind GeneratorResumeKind) !Value {
	realm := vm.realm()
	capability := new_promise_capability(mut vm, Value.from_object(realm.promise_constructor_record()))!
	receiver := vm.this_value()
	if receiver.is_object() {
		if mut execution := receiver.as_object().exotic_slots.generator_execution {
			if mut queue := execution.async_queue {
				queue.enqueue(&AsyncGeneratorRequest{value: vm.argument(0), kind: kind, capability: capability})
				execution.drain_async_generator(mut vm, mut queue)!
				return capability.promise
			}
		}
	}
	capability.settle(mut vm, true, execution_error_value(mut vm, realm,
		vm.throw_error(.type_error, 'AsyncGenerator method called on incompatible receiver')))!
	return capability.promise
}

fn (mut execution GeneratorExecution) drain_async_generator(mut vm VM, mut queue AsyncGeneratorQueue) ! {
	if queue.draining { return }
	queue.draining = true
	defer { queue.draining = false }
	for execution.state !in [.executing, .awaiting_return] {
		request := queue.head or { return }
		if execution.state == .suspended_start && request.kind != .normal {
			execution.state = .completed
			execution.context = none
		}
		if execution.state == .completed {
			match request.kind {
				.return_ {
					execution.state = .awaiting_return
					execution.await_generator_value(mut vm, request.value) or {
						execution.state = .completed
						complete_async_generator_step(mut vm, mut queue, execution_error_value(mut vm, execution.realm, err), true, true)!
					}
				}
				.throw_ { complete_async_generator_step(mut vm, mut queue, request.value, true, true)! }
				.normal { complete_async_generator_step(mut vm, mut queue, js_undefined(), true, false)! }
			}
		} else if request.kind == .return_ {
			// AsyncGeneratorUnwrapYieldResumption awaits a return before
			// forwarding it. A rejection resumes the yield with a throw.
			execution.state = .awaiting_return
			execution.await_generator_value(mut vm, request.value) or {
				execution.execute_async_generator_step(mut vm, mut queue,
					execution_error_value(mut vm, execution.realm, err), .throw_, none)!
			}
		} else {
			execution.execute_async_generator_step(mut vm, mut queue, request.value, request.kind, none)!
		}
	}
}

fn (mut execution GeneratorExecution) await_generator_value(mut vm VM, value Value) ! {
	mut queue := execution.async_queue or { return error('Await requires an async generator') }
	realm := execution.realm
	promise := promise_resolve(mut vm, Value.from_object(realm.promise_constructor_record()), value)!
	if queue.fulfilled.is_undefined() {
		owner := &execution
		queue.fulfilled = Value.from_object(NativeFunction.create(mut vm, realm, realm.function_prototype,
			fn [owner] (mut vm VM) !Value {
				mut generator := unsafe { &GeneratorExecution(owner) }
				generator.resume_async_generator_await(mut vm, vm.argument(0), false)!
				return js_undefined()
			}, 1, PropertyName.from_str(''), none).object)
		queue.rejected = Value.from_object(NativeFunction.create(mut vm, realm, realm.function_prototype,
			fn [owner] (mut vm VM) !Value {
				mut generator := unsafe { &GeneratorExecution(owner) }
				generator.resume_async_generator_await(mut vm, vm.argument(0), true)!
				return js_undefined()
			}, 1, PropertyName.from_str(''), none).object)
	}
	queue.promise = promise
	observe_promise_settlement(mut vm, promise, queue.fulfilled, queue.rejected)!
}

fn (mut execution GeneratorExecution) resume_async_generator_await(mut vm VM, value Value, rejected bool) ! {
	mut queue := execution.async_queue or { return error('Await requires an async generator') }
	queue.promise = js_undefined()
	queue.draining = true
	{
		defer { queue.draining = false }
		if execution.state == .awaiting_return {
			if execution.context == none {
				execution.state = .completed
				complete_async_generator_step(mut vm, mut queue, value, true, rejected)!
			} else {
				execution.execute_async_generator_step(mut vm, mut queue, value,
					if rejected { .throw_ } else { .return_ }, none)!
			}
		} else {
			execution.execute_async_generator_step(mut vm, mut queue, js_undefined(),
				.normal, AsyncGeneratorAwaitResult{value: value, rejected: rejected})!
		}
	}
	execution.drain_async_generator(mut vm, mut queue)!
}

fn (mut execution GeneratorExecution) execute_async_generator_step(mut vm VM, mut queue AsyncGeneratorQueue,
	value Value, kind GeneratorResumeKind, awaited ?AsyncGeneratorAwaitResult) ! {
	execution.state = .executing
	// Resuming an iterator is synchronous up to its first suspension. An
	// embedding checkpoint cannot run until the frame has been parked.
	vm.external_budget_depth++
	defer { vm.external_budget_depth-- }
	returned := execution.resume_frame(mut vm, value, kind, awaited) or {
		execution.state = .completed
		execution.context = none
		complete_async_generator_step(mut vm, mut queue, execution_error_value(mut vm, execution.realm, err), true, true)!
		return
	}
	if execution.state == .suspended_yield {
		complete_async_generator_step(mut vm, mut queue, returned, false, false)!
	} else if execution.context == none {
		execution.state = .completed
		complete_async_generator_step(mut vm, mut queue, returned, true, false)!
	}
}

fn complete_async_generator_step(mut vm VM, mut queue AsyncGeneratorQueue, value Value, done bool, rejected bool) ! {
	request := queue.head or { return error('Async generator has no request to complete') }
	queue.head = request.next
	if queue.head == none { queue.tail = none }
	result := if rejected { value } else {
		realm := vm.realm()
		Value.from_object(create_iterator_result_object(realm, value, done, realm.object_prototype))
	}
	request.capability.settle(mut vm, rejected, result)!
}
