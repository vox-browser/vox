// SPDX-License-Identifier: BSD-2-Clause
module libjs

enum AsyncDelegateResult {
	normal
	returned
	no_return_method
	close_for_missing_throw
}

// GetIterator(async) for yield*. A synchronous fallback uses the internal
// AsyncFromSyncIterator operations without exposing its adapter to author code.
fn get_async_iterator_for_delegation(mut vm VM, value Value) !&IteratorRecord {
	method := value.get_method_with_prototypes(mut vm,
		PropertyName.from_symbol(vm.well_known_symbol_async_iterator()), realm_primitive_prototypes())!
	if !method.is_undefined() { return get_iterator_from_method(mut vm, value, method) }
	mut iterator := get_iterator_sync_value(mut vm, value)!
	iterator.async_from_sync = true
	return iterator
}

fn async_delegate_call(mut vm VM, record Value, received Value, kind_value Value) !Value {
	mut iterator := record.get_iterator_record(mut vm)!
	kind := generator_delegate_kind(mut vm, kind_value)!
	iterator.async_delegate_result = if kind == .return_ { .returned } else { .normal }
	if iterator.async_from_sync {
		realm := vm.realm()
		capability := new_promise_capability(mut vm, Value.from_object(realm.promise_constructor_record()))!
		async_from_sync_delegate_step(mut vm, mut iterator, capability, received, kind) or {
			capability.settle(mut vm, true, execution_error_value(mut vm, realm, err))!
		}
		return capability.promise
	}
	receiver := Value.from_object(iterator.iterator)
	if kind == .normal { return call(mut vm, iterator.next_method, receiver, [received]) }
	method := iterator.iterator.get_method(mut vm, PropertyName.from_str(if kind == .return_ { 'return' } else { 'throw' }))!
	if !method.is_undefined() { return call(mut vm, method, receiver, [received]) }
	if kind == .return_ {
		iterator.async_delegate_result = .no_return_method
		return received
	}
	close := iterator.iterator.get_method(mut vm, iterator_return_key)!
	if close.is_undefined() { return vm.throw_error(.type_error, 'Delegated iterator does not have a throw method') }
	iterator.async_delegate_result = .close_for_missing_throw
	return call(mut vm, close, receiver, [])
}

fn async_delegate_result(mut vm VM, record Value, result Value) !Value {
	mut iterator := record.get_iterator_record(mut vm)!
	if iterator.async_delegate_result == .no_return_method {
		iterator.done = true
		return generator_delegate_packet(mut vm, result, true, true)
	}
	if !result.is_object() { return vm.throw_error_type(.type_error, .iterable_next_bad_return) }
	if iterator.async_delegate_result == .close_for_missing_throw {
		return vm.throw_error(.type_error, 'Delegated iterator does not have a throw method')
	}
	done := iterator_complete(mut vm, result.as_object())!
	iterator.done = done
	value := iterator_value(mut vm, result.as_object())!
	return generator_delegate_packet(mut vm, value, done, done && iterator.async_delegate_result == .returned)
}

fn async_from_sync_delegate_step(mut vm VM, mut iterator IteratorRecord, capability &JSPromiseCapability,
	received Value, kind GeneratorResumeKind) ! {
	realm := vm.realm()
	method := if kind == .normal { iterator.next_method } else {
		iterator.iterator.get_method(mut vm, PropertyName.from_str(if kind == .return_ { 'return' } else { 'throw' }))!
	}
	if kind != .normal && method.is_undefined() {
		if kind == .return_ {
			capability.settle(mut vm, false, Value.from_object(create_iterator_result_object(realm,
				received, true, realm.object_prototype)))!
			return
		}
		closed := iterator_close(mut vm, iterator, normal_completion(js_undefined()))
		if closed.is_error() { return closed.release_error() }
		return vm.throw_error(.type_error, 'Delegated iterator does not have a throw method')
	}
	result := call(mut vm, method, Value.from_object(iterator.iterator), [received])!
	if !result.is_object() { return vm.throw_error_type(.type_error, .iterable_next_bad_return) }
	done := iterator_complete(mut vm, result.as_object())!
	value := iterator_value(mut vm, result.as_object())!
	close_on_rejection := !done && kind != .return_
	wrapped := promise_resolve(mut vm, Value.from_object(realm.promise_constructor_record()), value) or {
		if close_on_rejection && is_throw_completion(err) {
			return iterator_close(mut vm, iterator, Completion{type_: .throw_, value: thrown_value(err)}).release_error()
		}
		return err
	}
	mut promise := wrapped.as_object().exotic_object_slots().promise_record or { return error('Iterator value has no Promise record') }
	on_value := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [realm, done] (mut vm VM) !Value {
		return Value.from_object(create_iterator_result_object(realm, vm.argument(0), done, realm.object_prototype))
	}, 1, PropertyName.from_str(''), none).object
	owner := &iterator
	on_error := if close_on_rejection {
		Value.from_object(NativeFunction.create(mut vm, realm, realm.function_prototype, fn [owner] (mut vm VM) !Value {
			return iterator_close(mut vm, owner, Completion{type_: .throw_, value: vm.argument(0)}).release_error()
		}, 1, PropertyName.from_str(''), none).object)
	} else { js_undefined() }
	perform_promise_then(mut vm, mut promise, Value.from_object(on_value), on_error, capability)
}
