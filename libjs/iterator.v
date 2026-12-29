module libjs

import os

// Runtime/Iterator.{h,cpp}: synchronous iterator records, stepping, closing,
// and collection. Async iterators and Iterator helpers are separate slices.

// Share immutable protocol keys across iterator steps and result objects.
const iterator_next_key = PropertyName.from_str('next')
const iterator_done_key = PropertyName.from_str('done')
const iterator_value_key = PropertyName.from_str('value')
const iterator_return_key = PropertyName.from_str('return')
const capture_native_step = os.getenv('VOX_LIBJS_CAPTURE_NATIVE_STEP') != '0'
const trace_capture_native_step = os.getenv('VOX_TRACE_LIBJS_CAPTURE_NATIVE_STEP') == '1'
const direct_iterator_value_steps = os.getenv('VOX_LIBJS_DIRECT_ITERATOR_VALUE_STEPS') != '0'
const direct_sync_iterator_dispatch = os.getenv('VOX_LIBJS_DIRECT_SYNC_ITERATOR_DISPATCH') != '0'
const direct_array_iterator_acquisition = os.getenv('VOX_LIBJS_DIRECT_ARRAY_ITERATOR_ACQUISITION') != '0'
const packed_array_iterator_without_frame = direct_iterator_value_steps
	&& os.getenv('VOX_LIBJS_PACKED_ARRAY_ITERATOR_WITHOUT_FRAME') != '0'

@[heap]
pub struct IteratorRecord {
	value_tag ValueTag = .iterator_record
pub:
	iterator    &Object
	next_method Value
pub mut:
	done bool
mut:
	async_from_sync bool
	packed_array_next bool
	captured_step &NativeFunction = unsafe { nil }
	async_delegate_result AsyncDelegateResult
}

fn (value Value) get_iterator_record(mut vm VM) !&IteratorRecord {
	if value.tag() != .iterator_record { return vm.throw_error(.internal_error, 'Invalid iterator record') }
	return unsafe { &IteratorRecord(value.cell()) }
}

fn (mut vm VM) step_sync_iterator(value Value, branch_on_done bool) !IteratorStepValue {
	mut record := value.get_iterator_record(mut vm)!
	// Destructuring can request another element after exhaustion. For-of
	// and spread take their exit branch at the first exhausted step.
	if !branch_on_done && record.done {
		return IteratorStepValue{done: true, value: js_undefined()}
	}
	return iterator_step_value(mut vm, mut record)
}

fn (mut vm VM) execute_sync_iterator_advance(mut frame ExecutionContext,
	instruction &Instruction, input u32, destination u32) !u32 {
	value := frame.checked_dispatch_value(input)!
	if value.is_special_empty_value() {
		return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
	}
	next := frame.program_counter + 1
	branch_on_done := instruction.op == .sync_iterator_next
	step := vm.step_sync_iterator(value, branch_on_done)!
	if step.done && branch_on_done { return instruction.target }
	// Iterator methods and accessors may call into JavaScript. Use the
	// current frame storage after the callback returns.
	frame.store_dispatch_value(destination, step.value)!
	return next
}

// IteratorStep only checks completion. Its value is an undefined sentinel;
// IteratorStepValue requests and consumes the value getter's completion.
pub struct IterationResult {
pub:
	done  Value
	value Completion
}

// These records represent IterationResultOrDone and Optional<Value> without
// conflating a yielded undefined with exhaustion.
pub struct IteratorStep {
pub:
	done   bool
	result IterationResult
}

pub struct IteratorStepValue {
pub:
	done  bool
	value Value
}

type NativeIteratorStep = fn (mut vm VM) !IteratorStepValue

pub fn get_iterator_direct(mut vm VM, object &Object) !&IteratorRecord {
	next_method := object.get(mut vm, iterator_next_key)!
	mut packed_array_next := false
	// Qualify the method selected by GetIterator, which may outlive later
	// replacements of the prototype property.
	if packed_array_iterator_without_frame {
		if iterator := object.exotic_slots.array_iterator {
			target := iterator.array
			if iterator.iteration_kind == .value && target.is_object()
				&& target.as_object().has_dense_array_properties() {
				if function := native_iterator_step_function(next_method) {
					packed_array_next = function.intrinsic_array_iterator_next
				}
			}
		}
	}
	return &IteratorRecord{iterator: object, next_method: next_method, packed_array_next: packed_array_next}
}

pub fn get_iterator_from_method(mut vm VM, value Value, method Value) !&IteratorRecord {
	if direct_array_iterator_acquisition && value.is_object() {
		realm := vm.realm()
		// GetMethod has already run. The realm's original values function
		// only allocates for an object receiver, so it needs no call frame.
		if method.bits == realm.array_prototype_values.bits && method.is_object()
			&& vm.has_space_for_iterator_frame() {
			iterator := create_array_iterator_for_object(realm, value, .value)
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.direct_array_iterator_acquisitions++ }
			}
			return get_iterator_direct(mut vm, iterator.object)
		}
	}
	iterator := call(mut vm, method, value, []Value{})!
	if !iterator.is_object() { return vm.throw_error_type(.type_error, .not_iterable, value.str()) }
	return get_iterator_direct(mut vm, iterator.as_object())
}

// The object-receiver synchronous branch of GetIterator. Primitive String's
// @@iterator lookup depends on the not-yet-translated String prototype.
pub fn get_iterator_sync(mut vm VM, object &Object) !&IteratorRecord {
	method := object.get_method(mut vm, PropertyName.from_symbol(vm.well_known_symbol_iterator()))!
	if method.is_undefined() {
		return vm.throw_error_type(.type_error, .not_iterable, Value.from_object(object).str())
	}
	return get_iterator_from_method(mut vm, Value.from_object(object), method)
}

pub fn iterator_next(mut vm VM, mut record IteratorRecord, value ?Value) !&Object {
	call_arguments := if supplied := value { [supplied] } else { []Value{} }
	result := call(mut vm, record.next_method, Value.from_object(record.iterator), call_arguments) or {
		record.done = true
		return err
	}
	if !result.is_object() {
		record.done = true
		return vm.throw_error_type(.type_error, .iterable_next_bad_return)
	}
	return result.as_object()
}

pub fn iterator_complete(mut vm VM, result &Object) !bool {
	return result.get(mut vm, iterator_done_key)!.to_boolean()
}

pub fn iterator_value(mut vm VM, result &Object) !Value {
	return result.get(mut vm, iterator_value_key)
}

pub fn iterator_step(mut vm VM, mut record IteratorRecord) !IteratorStep {
	return iterator_step_impl(mut vm, mut record, false, true)
}

fn iterator_step_impl(mut vm VM, mut record IteratorRecord, with_value bool, check_native bool) !IteratorStep {
	if check_native {
		if mut function := record.native_step() {
			step := record.run_native_iterator_step(mut vm, mut function)!
			if step.done { return IteratorStep{done: true} }
			return IteratorStep{result: IterationResult{done: Value.from_bool(false),
				value: normal_completion(if with_value { step.value } else { js_undefined() })}}
		}
	}
	result := iterator_next(mut vm, mut record, none)!
	done := result.get(mut vm, iterator_done_key) or {
		record.done = true
		return err
	}
	if done.to_boolean() {
		record.done = true
		return IteratorStep{done: true}
	}
	value := if !with_value {
		normal_completion(js_undefined())
	} else if yielded := iterator_value(mut vm, result) {
		normal_completion(yielded)
	} else {
		completion_from_error(err)
	}
	return IteratorStep{result: IterationResult{done: done, value: value}}
}

@[inline]
fn native_iterator_step_function(method Value) ?&NativeFunction {
	if !use_native_iterator_steps() || !method.is_object() { return none }
	function := method.as_object().callable() or { return none }
	if function is NativeFunction && function.iterator_step != unsafe { nil } { return function }
	return none
}

// GetIterator captures next_method once. Remember its native dispatch
// only after a successful lookup, so packed arrays pay no extra lookup.
// Profiling can still request ordinary calls between steps.
@[inline]
fn (mut record IteratorRecord) native_step() ?&NativeFunction {
	if capture_native_step && record.captured_step != unsafe { nil }
		&& !record.next_method.as_object().function_slots.callable_replaced {
		if !use_native_iterator_steps() { return none }
		if trace_capture_native_step { eprintln('VOX_LIBJS_CAPTURE_NATIVE_STEP') }
		return record.captured_step
	}
	function := native_iterator_step_function(record.next_method) or { return none }
	if capture_native_step { record.captured_step = function }
	return function
}

fn (mut record IteratorRecord) run_native_iterator_step(mut vm VM, mut function NativeFunction) !IteratorStepValue {
	step := function.step_iterator(mut vm, Value.from_object(record.iterator)) or {
		record.done = true
		return err
	}
	if step.done {
		record.done = true
		return IteratorStepValue{done: true, value: js_undefined()}
	}
	return step
}

fn use_native_iterator_steps() bool {
	$if test {
		if builtin_profile_enabled { return false }
	}
	return true
}

// Internal consumers keep the original native frame for getters and errors.
fn (mut function NativeFunction) step_iterator(mut vm VM, receiver Value) !IteratorStepValue {
	if use_native_frame_slots() { return function.step_iterator_in_native_frame(mut vm, receiver) }
	mut stack := vm.interpreter_stack()
	mark := stack.top()
	defer { stack.deallocate(mark) }
	function.push_call_frame(mut vm, mut stack, receiver, []Value{})!
	defer { vm.pop_current_context() }
	return function.iterator_step(mut vm)
}

// step_iterator() in the depth's native frame (native_call_frames.v).
fn (mut function NativeFunction) step_iterator_in_native_frame(mut vm VM, receiver Value) !IteratorStepValue {
	mut stack := vm.interpreter_stack()
	mark := stack.top()
	mut callee := stack.allocate_native_frame(0) or {
		return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
	}
	defer { stack.release_native_frame(mut callee, mark) }
	function.enter_call_frame(mut vm, mut callee, receiver, []Value{})!
	defer { vm.pop_current_context() }
	return function.iterator_step(mut vm)
}

pub fn iterator_step_value(mut vm VM, mut record IteratorRecord) !IteratorStepValue {
	if packed_array_iterator_without_frame && record.packed_array_next && use_native_iterator_steps() {
		if step := record.step_packed_array_without_frame(mut vm) {
			if step.done { record.done = true }
			if mut tier := vm.native_tier {
				if tier.diagnostics {
					tier.activity.direct_iterator_value_steps++
					tier.activity.packed_array_iterator_frame_elisions++
				}
			}
			return step
		}
	}
	if direct_iterator_value_steps {
		if mut function := record.native_step() {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.direct_iterator_value_steps++ }
			}
			if keyed_iterator_without_frame && function.intrinsic_keyed_next {
				if step := record.step_keyed_without_frame(mut vm, function.keyed_next_is_map) {
					if step.done { record.done = true }
					if mut tier := vm.native_tier {
						if tier.diagnostics {
							tier.activity.keyed_iterator_frame_elisions++
							count := tier.activity.keyed_iterator_frame_elisions
							if count & (count - 1) == 0 { eprintln('VOX_KEYED_ITERATOR frame_elisions=${count}') }
						}
					}
					return step
				}
			}
			return record.run_native_iterator_step(mut vm, mut function)
		}
	}
	step := iterator_step_impl(mut vm, mut record, true, !direct_iterator_value_steps)!
	if step.done { return IteratorStepValue{done: true, value: js_undefined()} }
	if step.result.value.is_error() {
		record.done = true
		return step.result.value.release_error()
	}
	return IteratorStepValue{value: step.result.value.value}
}

fn (mut record IteratorRecord) step_packed_array_without_frame(mut vm VM) ?IteratorStepValue {
	mut iterator := record.iterator.exotic_slots.array_iterator or { return none }
	if iterator.iteration_kind != .value { return none }
	target := iterator.array
	if target.is_undefined() {
		if !vm.has_space_for_iterator_frame() { return none }
		return IteratorStepValue{done: true, value: js_undefined()}
	}
	if !target.is_object() { return none }
	return iterator.step_packed_array_value(mut vm, target.as_object(), true)
}

// Limit failures use the ordinary call path before the iterator advances.
@[inline]
fn (vm &VM) has_space_for_iterator_frame() bool {
	return vm.interpreter_stack_.top_ + frame_size_in_bytes(0) <= vm.interpreter_stack_.limit
		&& !vm.did_reach_stack_space_limit()
}

pub fn iterator_close(mut vm VM, record &IteratorRecord, completion Completion) Completion {
	method := record.iterator.get_method(mut vm, iterator_return_key) or {
		if completion.is_error() { return completion }
		return completion_from_error(err)
	}
	if method.is_undefined() { return completion }
	inner := if value := call(mut vm, method, Value.from_object(record.iterator), []Value{}) {
		normal_completion(value)
	} else {
		completion_from_error(err)
	}
	if completion.is_error() { return completion }
	if inner.is_error() { return inner }
	if !inner.value.is_object() {
		return completion_from_error(vm.throw_error_type(.type_error, .iterable_return_bad_return))
	}
	return completion
}

pub fn iterator_close_all(mut vm VM, records []&IteratorRecord, completion Completion) Completion {
	mut result := completion
	for index := records.len; index > 0; index-- {
		result = iterator_close(mut vm, records[index - 1], result)
	}
	return result
}

// CreateIteratorResultObject's prototype is supplied explicitly until the
// Object intrinsic graph is translated. Premade shapes use ordinary storage.
pub fn create_iterator_result_object(realm &Realm, value Value, done bool, prototype ?&Object) &Object {
	mut object := Object.create(realm, prototype)
	attributes := attribute_writable | attribute_enumerable | attribute_configurable
	object.define_direct_property(iterator_value_key, value, attributes)
	object.define_direct_property(iterator_done_key, Value.from_bool(done), attributes)
	return object
}

pub fn iterator_to_list(mut vm VM, mut record IteratorRecord) ![]Value {
	mut values := []Value{}
	for {
		next := iterator_step_value(mut vm, mut record)!
		if next.done { return values }
		values << next.value
	}
	return values
}
