// SPDX-License-Identifier: BSD-2-Clause
module libjs

// Rust generate_yield_from's synchronous path. The compiler keeps the received
// completion and iterator across yields. The host step implements observable
// next/throw/return calls; yielded iterator results retain their own identity.
fn (mut generator BytecodeGenerator) yield_from_expression(mut vm VM, iterable Operand) !Operand {
	iterator := generator.temporary()
	asynchronous := generator.async_generator_function
	generator.emit(Instruction{op: if asynchronous { .get_async_iterator } else { .get_sync_iterator }, dst: iterator, lhs: iterable})
	received := generator.temporary()
	kind := generator.temporary()
	generator.emit(Instruction{op: .mov, dst: received, lhs: generator.constant(js_undefined())})
	generator.emit(Instruction{op: .mov, dst: kind, lhs: generator.constant(Value.from_i32(i32(GeneratorResumeKind.normal)))})
	start := u32(generator.executable.instructions.len)
	packet := generator.temporary()
	if asynchronous {
		pending := generator.temporary()
		generator.emit(Instruction{op: .async_delegate_call, dst: pending, lhs: iterator, rhs: received, src: kind})
		result := generator.emit_await(pending)
		generator.emit(Instruction{op: .async_delegate_result, dst: packet, lhs: iterator, rhs: result})
	} else {
		generator.emit(Instruction{op: .generator_delegate_step, dst: packet, lhs: iterator, rhs: received, src: kind})
	}
	done := generator.temporary()
	generator.emit(Instruction{op: .get_property, dst: done, lhs: packet, rhs: generator.constant(Value.from_string(vm.create_string_from_str('done')))})
	finished := generator.emit(Instruction{op: .jump_if_true, lhs: done})
	inner_result := generator.temporary()
	generator.emit(Instruction{op: .get_property, dst: inner_result, lhs: packet, rhs: generator.constant(Value.from_string(vm.create_string_from_str('value')))})
	generator.emit(Instruction{op: if asynchronous { .yield_value } else { .yield_iterator_result }, lhs: inner_result})
	generator.emit(Instruction{op: .get_generator_resume_value, dst: received})
	generator.emit(Instruction{op: .get_generator_resume_kind, dst: kind})
	generator.emit(Instruction{op: .jump, target: start})
	generator.patch(finished)
	generator.emit(Instruction{op: .get_property, dst: received, lhs: packet, rhs: generator.constant(Value.from_string(vm.create_string_from_str('value')))})
	returning := generator.temporary()
	generator.emit(Instruction{op: .get_property, dst: returning, lhs: packet, rhs: generator.constant(Value.from_string(vm.create_string_from_str('return')))})
	normal := generator.emit(Instruction{op: .jump_if_false, lhs: returning})
	generator.emit_return(received)
	generator.patch(normal)
	return received
}

fn generator_delegate_packet(mut vm VM, value Value, done bool, returning bool) Value {
	mut packet := Object.create(vm.realm(), none)
	packet.class_name = '#GeneratorDelegateResult'
	packet.define_direct_property(PropertyName.from_str('value'), value, 0)
	packet.define_direct_property(PropertyName.from_str('done'), Value.from_bool(done), 0)
	packet.define_direct_property(PropertyName.from_str('return'), Value.from_bool(returning), 0)
	return Value.from_object(packet)
}

fn generator_delegate_step(mut vm VM, record Value, received Value, kind_value Value) !Value {
	mut iterator := record.get_iterator_record(mut vm)!
	kind := generator_delegate_kind(mut vm, kind_value)!
	mut result := js_undefined()
	if kind == .normal {
		result = call(mut vm, iterator.next_method, Value.from_object(iterator.iterator), [received])!
	} else {
		method := iterator.iterator.get_method(mut vm, PropertyName.from_str(if kind == .throw_ { 'throw' } else { 'return' }))!
		if method.is_undefined() {
			if kind == .return_ {
				iterator.done = true
				return generator_delegate_packet(mut vm, received, true, true)
			}
			closed := iterator_close(mut vm, iterator, normal_completion(js_undefined()))
			if closed.is_error() { return closed.release_error() }
			return vm.throw_error(.type_error, 'Delegated iterator does not have a throw method')
		}
		result = call(mut vm, method, Value.from_object(iterator.iterator), [received])!
	}
	if !result.is_object() { return vm.throw_error_type(.type_error, .iterable_next_bad_return) }
	if !iterator_complete(mut vm, result.as_object())! {
		return generator_delegate_packet(mut vm, result, false, false)
	}
	iterator.done = true
	value := iterator_value(mut vm, result.as_object())!
	return generator_delegate_packet(mut vm, value, true, kind == .return_)
}

fn generator_delegate_kind(mut vm VM, value Value) !GeneratorResumeKind {
	if !value.is_number() || value.as_double() !in [f64(0), 1, 2] {
		return vm.throw_error(.internal_error, 'Invalid generator resume completion')
	}
	return unsafe { GeneratorResumeKind(int(value.as_double())) }
}
