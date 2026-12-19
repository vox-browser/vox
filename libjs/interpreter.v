module libjs

import math.big
import os
import platform

const reference_binding_writes = os.getenv('VOX_LIBJS_REFERENCE_BINDING_WRITES') == '1'
const direct_binding_write_dispatch = os.getenv('VOX_LIBJS_DIRECT_BINDING_WRITE_DISPATCH') != '0'
const direct_binding_creation_dispatch = os.getenv('VOX_LIBJS_DIRECT_BINDING_CREATION_DISPATCH') != '0'
const direct_variable_write_dispatch = os.getenv('VOX_LIBJS_DIRECT_VARIABLE_WRITE_DISPATCH') != '0'
const direct_this_dispatch = os.getenv('VOX_LIBJS_DIRECT_THIS_DISPATCH') != '0'
const direct_in_dispatch = os.getenv('VOX_LIBJS_DIRECT_IN_DISPATCH') != '0'
const direct_addition_dispatch = os.getenv('VOX_LIBJS_DIRECT_ADDITION_DISPATCH') != '0'
const resolve_slow_operands = os.getenv('VOX_LIBJS_RESOLVE_SLOW_OPERANDS') == '1'
const filter_bytecode_completion_checks = os.getenv('VOX_LIBJS_FILTER_BYTECODE_COMPLETION_CHECKS') != '0'

// Fuse a comparison with the jump_if_false that consumes its result: both run in
// one dispatch, and the skipped instruction's budget is still charged.
const fuse_compare_branches = os.getenv('VOX_LIBJS_FUSE_COMPARE_BRANCHES') != '0'

$if test {
	__global compare_branch_fusion_disabled bool
	pub fn set_compare_branch_fusion_for_testing(enabled bool) {
		compare_branch_fusion_disabled = !enabled
	}
}

@[inline]
fn use_compare_branch_fusion() bool {
	if !fuse_compare_branches { return false }
	$if test {
		if compare_branch_fusion_disabled { return false }
	}
	return true
}

// Fuse the loop tail: an increment followed by the unconditional jump back to
// the loop head executes both in one dispatch.
const fuse_increment_jump = os.getenv('VOX_LIBJS_FUSE_INCREMENT_JUMP') != '0'

$if test {
	__global increment_jump_fusion_disabled bool
	pub fn set_increment_jump_fusion_for_testing(enabled bool) {
		increment_jump_fusion_disabled = !enabled
	}
}

@[inline]
fn use_increment_jump_fusion() bool {
	if !fuse_increment_jump { return false }
	$if test {
		if increment_jump_fusion_disabled { return false }
	}
	return true
}

// Fuse a move with the instruction that consumes its destination: a
// define_property or put_property whose source operand is the moved value runs
// in the move's dispatch.
const fuse_move_consumers = os.getenv('VOX_LIBJS_FUSE_MOVE_CONSUMERS') != '0'

$if test {
	__global move_consumer_fusion_disabled bool
	pub fn set_move_consumer_fusion_for_testing(enabled bool) {
		move_consumer_fusion_disabled = !enabled
	}
}

@[inline]
fn use_move_consumer_fusion() bool {
	if !fuse_move_consumers { return false }
	$if test {
		if move_consumer_fusion_disabled { return false }
	}
	return true
}

// Charge the instruction a fusion skips. The skipped instruction would have
// been charged at the top of the next dispatch, before it executed, so budget
// exhaustion order and the frame's error PC stay identical.
@[inline]
fn (mut vm VM) charge_fused_instruction(mut frame ExecutionContext, pc u32, budget_active bool) ! {
	if !budget_active { return }
	if vm.instruction_budget != 0 {
		vm.instruction_budget--
		return
	}
	frame.program_counter = pc
	vm.consume_execution_budget()!
}

@[inline]
fn (op OpCode) completes_bytecode_frame() bool {
	return op in [.end, .await_value, .generator_start, .yield_value, .yield_iterator_result]
}

pub struct ExecutionLimits {
pub:
	// Zero permits unlimited instructions, matching upstream execution.
	max_instructions u64
}

// Native host algorithms share the caller's budget with bytecode and callbacks.
pub fn (mut vm VM) consume_execution_budget() ! {
	if vm.instruction_budget_active {
		if vm.instruction_budget == 0 {
			// Unwinding an exhausted entry can revisit this guard through catch or
			// finally. Keep the original failure and traceback at its first site.
			if failure := vm.instruction_budget_error { return failure }
			failure := vm.throw_error(.internal_error, 'LibJS instruction budget exceeded')
			vm.instruction_budget_error = failure
			return failure
		}
		vm.instruction_budget--
	}
}

const direct_typeof_dispatch = os.getenv('VOX_LIBJS_DIRECT_TYPEOF_DISPATCH') != '0'

fn typeof_value(value Value) string {
	if value.is_function() { return 'function' }
	return match value.tag() {
		.undefined { 'undefined' }
		.boolean { 'boolean' }
		.int32, .double { 'number' }
		.string { 'string' }
		.symbol { 'symbol' }
		.bigint { 'bigint' }
		else { 'object' }
	}
}

// All type names are immutable and rooted by the VM before execution.
@[inline]
fn (vm &VM) cached_typeof(value Value) Value {
	text := match value.tag() {
		.undefined { vm.cached_strings.undefined }
		.boolean { vm.cached_strings.boolean }
		.int32, .double { vm.cached_strings.number }
		.string { vm.cached_strings.string }
		.symbol { vm.cached_strings.symbol }
		.bigint { vm.cached_strings.bigint }
		.object {
			object := unsafe { &Object(value.bits) }
			if object.function_slots.callable != none {
				vm.cached_strings.function
			} else {
				vm.cached_strings.object
			}
		}
		else { vm.cached_strings.object }
	}
	return Value.from_string(text)
}

fn (mut vm VM) typeof_result(value Value) Value {
	if direct_typeof_dispatch { return vm.cached_typeof(value) }
	return Value.from_string(vm.create_string_from_str(typeof_value(value)))
}

// Borrow the executable-owned instruction. A value parameter passed on to
// reference-taking slow paths makes V heap-copy it on every dispatched step.
fn (mut vm VM) execute_instruction(instruction &Instruction, executable &Executable, slots &OperandSlots) !u32 {
	mut frame := vm.current_context()
	mut next := frame.program_counter + 1
	mut left := Value{}
	mut right := Value{}
	mut source := Value{}
	input_count := instruction.dispatch_input_count()
	if checked_interpreter_operands {
		for index in 0 .. input_count {
			operand := instruction.input_operand(index)
			value := frame.values[operand.slot(executable, frame.argument_count, false)!]
			if value.is_special_empty_value() {
				return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
			}
			match index {
				0 { left = value }
				1 { right = value }
				else { source = value }
			}
		}
	} else if input_count > 0 {
		// The VM has validated these slots. Load the fixed operand fields
		// directly, including for a callback from the native tier.
		unsafe {
			values := &Value(frame.values.data)
			if slots != nil {
				left = values[slots.lhs]
				if input_count > 1 { right = values[slots.rhs] }
				if input_count > 2 { source = values[slots.src] }
			} else {
				left = values[instruction.lhs.validated_slot(executable)]
				if input_count > 1 { right = values[instruction.rhs.validated_slot(executable)] }
				if input_count > 2 { source = values[instruction.src.validated_slot(executable)] }
			}
		}
		// Keep this check local to the common dispatch, including native fallback.
		if u64(left.bits) == value_empty_bits || u64(right.bits) == value_empty_bits
			|| u64(source.bits) == value_empty_bits {
			return vm.throw_error(.internal_error, 'Bytecode read an uninitialized operand')
		}
	}
	mut result := Value{}
	// V emits this match as an if-chain in source order; the most frequent
	// operations that the dispatch loop does not handle inline come first.
	match instruction.op {
		.call, .construct, .super_construct {
			result = vm.execute_call_instruction(instruction, executable, left, right)!
		}
		.get_property {
			result = vm.execute_property_read_at(left, right, instruction.rhs, instruction.strict,
				executable.property_hint(frame.program_counter), false)!
		}
		.get_binding, .typeof_binding {
			result = vm.execute_binding_read(instruction, executable, false)!
		}
		.put_property {
			vm.execute_normal_property_write(instruction, executable, left, right, source)!
		}
		.get_callee_and_this {
			value, this_value := vm.execute_callee_read(instruction, executable, false)!
			if checked_interpreter_operands {
				frame.values[instruction.dst.slot(executable, frame.argument_count, true)!] = value
				frame.values[instruction.rhs.slot(executable, frame.argument_count, true)!] = this_value
			} else {
				unsafe {
					mut values := &Value(frame.values.data)
					if slots != nil {
						values[slots.dst] = value
						values[slots.rhs] = this_value
					} else {
						values[instruction.dst.validated_slot(executable)] = value
						values[instruction.rhs.validated_slot(executable)] = this_value
					}
				}
			}
			return next
		}
		.jump_if_true {
			if left.to_boolean() { next = instruction.target }
		}
		.jump_if_false {
			if !left.to_boolean() { next = instruction.target }
		}
		.jump_if_nullish {
			if left.is_nullish() { next = instruction.target }
		}
		.strict_equals {
			result = Value.from_bool(is_strictly_equal(left, right))
		}
		.strict_inequals {
			result = Value.from_bool(!is_strictly_equal(left, right))
		}
		.resolve_this_binding {
			result = vm.resolve_this_binding()!
		}
		.end {
			vm.do_return(left)
			return executable.bytecode_length
		}
		.new_object {
			result = vm.allocate_object_literal(instruction.identifier)
		}
		.define_property {
			vm.define_literal_operand(instruction, left, right, source)!
		}
		.new_array {
			result = vm.allocate_array_literal(left.as_double())!
		}
		.set_binding, .initialize_binding {
			vm.execute_binding_write(instruction, executable, left)!
		}
		.set_variable {
			vm.execute_variable_write(frame, instruction, executable, left, false)!
		}
		.not_op {
			result = Value.from_bool(!left.to_boolean())
		}
		.typeof_op {
			result = vm.typeof_result(left)
		}
		.enter_scope {
			frame.lexical_environment = Environment(DeclarativeEnvironment.create(frame.lexical_environment))
			frame.lexical_scope_depth++
		}
		.enter_object_scope {
			object := left.to_object_with_prototypes(mut vm, realm_primitive_prototypes())!
			frame.lexical_environment = Environment(ObjectEnvironment.create(object, true, frame.lexical_environment))
			frame.lexical_scope_depth++
		}
		.leave_scope {
			frame.leave_lexical_scope()!
		}
		.new_function, .new_function_with_name {
			result = vm.allocate_function_literal(instruction, executable, left)!
		}
		.mov {
			result = left
		}
		.nop {}
		.generator_start {
			mut execution := frame.generator_execution or { return error('Generator start requires a generator frame') }
			function := execution.function or { return error('Generator start requires its creating function') }
			prototype := function.object.get(mut vm, PropertyName.from_str('prototype'))!
			fallback := if execution.async_queue == none {
				execution.realm.generator_prototype
			} else {
				execution.realm.async_generator_prototype
			}
			mut object := Object.create(execution.realm, if prototype.is_object() {
				?&Object(prototype.as_object())
			} else {
				fallback
			})
			object.mut_exotic_slots().generator_execution = execution
			// The saved frame owns the function while suspended. A completed
			// generator must not retain the creating function's lexical scope.
			execution.function = none
			execution.suspend(mut frame, .suspended_start)
			vm.set_reg(register_return_value, Value.from_object(object))
			return executable.bytecode_length
		}
		.yield_value, .yield_iterator_result {
			mut execution := frame.generator_execution or { return error('Yield requires a generator frame') }
			frame.yield_value_is_iterator_result = instruction.op == .yield_iterator_result
			execution.suspend(mut frame, .suspended_yield)
			vm.set_reg(register_return_value, left)
			return executable.bytecode_length
		}
		.get_generator_resume_kind { result = Value.from_i32(i32(frame.generator_resume_kind)) }
		.get_generator_resume_value { result = frame.generator_resume_value }
		.generator_delegate_step { result = generator_delegate_step(mut vm, left, right, source)! }
		.async_delegate_call { result = async_delegate_call(mut vm, left, right, source)! }
		.async_delegate_result { result = async_delegate_result(mut vm, left, right)! }
		.import_call { result = perform_import_call(mut vm, left, right)! }
		.get_template_object { result = vm.get_template_object(executable, instruction)! }
		.await_value {
			if mut execution := frame.async_execution {
				execution.suspend(mut vm, mut frame, left)!
			} else if mut execution := frame.generator_execution {
				execution.await_generator_value(mut vm, left)!
				frame.yield_is_await = true
				execution.suspend(mut frame, .executing)
			} else {
				return error('Await requires an async execution context')
			}
			return executable.bytecode_length
		}
		.resume_async {
			result = frame.async_resume_value
			rejected := frame.async_resume_rejected
			frame.async_resume_value = js_undefined()
			frame.async_resume_rejected = false
			if rejected { return throw_completion(result) }
		}
		.copy_data_properties {
			if !right.is_nullish() {
				mut target := left.as_object()
				object := right.to_object_with_prototypes(mut vm, realm_primitive_prototypes())!
				copy_enumerable_own_properties(mut vm, mut target, object, [])!
			}
		}
		.to_string { result = Value.from_string(left.to_primitive_string(mut vm)!) }
		.get_new_target { result = vm.get_new_target() }
		.get_super_constructor { result = get_super_constructor(mut vm)! }
		.resolve_super_reference { result = resolve_super_reference(mut vm, left)! }
		.get_super_this { result = super_property_base(mut vm, left)!.receiver }
		.get_super_property, .put_super_property, .delete_super_property {
			base := super_property_base(mut vm, left)!
			if instruction.op == .delete_super_property {
				// Delete rejects a Super Reference before ToObject/ToPropertyKey.
				return vm.throw_error_type(.reference_error, .unsupported_delete_super_property)
			}
			if base.base.is_nullish() {
				return vm.throw_error_type(.type_error, .to_object_null_or_undefined)
			}
			key := right.to_property_key(mut vm)!
			reference := Reference.for_value(base.base, key, base.receiver, instruction.strict)
			if instruction.op == .put_super_property {
				reference.put_value(mut vm, source)!
			} else {
				result = reference.get_value(mut vm)!
			}
		}
		.record_empty_class_field {
			record_class_field(mut vm, left, right.to_property_key(mut vm)!, source, instruction.identifier == 1, instruction.strict)!
		}
		.record_class_static_block { record_class_static_block(mut vm, left, right)! }
		.enter_class_private_environment {
			enter_class_private_environment(mut vm, executable, instruction)!
		}
		.record_private_class_method {
			record_private_class_method(mut vm, left, right, source, instruction.identifier, instruction.target == 1)!
		}
		.get_private {
			result = make_private_reference(vm, left, resolve_class_private_name(mut vm, right)!.description).get_value(mut vm)!
		}
		.put_private {
			make_private_reference(vm, left, resolve_class_private_name(mut vm, right)!.description).put_value(mut vm, source)!
		}
		.has_private {
			if !left.is_object() {
				return vm.throw_error(.type_error, 'Private in requires an object')
			}
			result = Value.from_bool(left.as_object().private_element_find(resolve_class_private_name(mut vm, right)!) != none)
		}
		.new_class_field_initializer {
			result = Value.from_object(create_class_field_initializer(mut vm, executable, instruction.identifier, left.to_property_key(mut vm)!)!)
		}
		.initialize_empty_static_fields { initialize_empty_static_fields(mut vm, left)! }
		.get_argument { result = frame.argument(instruction.identifier) }
		.get_rest_arguments {
			result = Value.from_object(vm.create_rest_arguments(frame, instruction.identifier)!.object)
		}
		.enter_function_body { enter_function_body(mut vm, mut frame, executable, false)! }
		.sync_iterator_next, .sync_iterator_step_value {
			branch_on_done := instruction.op == .sync_iterator_next
			step := vm.step_sync_iterator(left, branch_on_done)!
			if step.done && branch_on_done { return instruction.target }
			result = step.value
		}
		.sync_iterator_elide, .sync_iterator_to_array {
			mut record := left.get_iterator_record(mut vm)!
			if instruction.op == .sync_iterator_to_array {
				mut values := []Value{}
				for !record.done {
					vm.consume_execution_budget()!
					step := iterator_step_value(mut vm, mut record)!
					if !step.done { values << step.value }
				}
				result = Value.from_object(ArrayObject.create_from(mut vm, vm.realm(), values, vm.realm().array_prototype_record())!.object)
			} else if !record.done {
				iterator_step(mut vm, mut record)!
			}
		}
		.get_sync_iterator {
			record := get_iterator_sync_value(mut vm, left)!
			result = value_from_cell(voidptr(record))
		}
		.get_async_iterator {
			record := get_async_iterator_for_delegation(mut vm, left)!
			result = value_from_cell(voidptr(record))
		}
		.close_sync_iterator, .close_sync_iterator_throw {
			mut record := left.get_iterator_record(mut vm)!
			if !record.done {
				record.done = true
				completion := if instruction.op == .close_sync_iterator_throw {
					Completion{ type_: .throw_, value: right }
				} else {
					normal_completion(js_undefined())
				}
				closed := iterator_close(mut vm, record, completion)
				if instruction.op == .close_sync_iterator && closed.is_error() {
					return closed.release_error()
				}
			}
		}
		.get_object_property_iterator {
			result = value_from_cell(voidptr(create_property_name_iterator(mut vm, left)!))
		}
		.property_name_iterator_next {
			if left.tag() != .property_name_iterator {
				return vm.throw_error(.internal_error, 'Invalid property-name iterator')
			}
			mut iterator := unsafe { &PropertyNameIterator(left.cell()) }
			step := iterator.next(mut vm)!
			if step.done { return instruction.target }
			result = step.value
		}
		.require_object_coercible {
			if left.is_nullish() {
				return vm.throw_error_type(.type_error, .to_object_null_or_undefined)
			}
		}
		.to_property_key { result = property_key_value(mut vm, left)! }
		.copy_object_excluding_keys {
			mut excluded := []PropertyName{cap: int(instruction.arguments.len)}
			for operand in executable.arguments_of(instruction.arguments) {
				key := frame.values[operand.slot(executable, frame.argument_count, false)!]
				if key.is_special_empty_value() {
					return vm.throw_error(.internal_error, 'Uninitialized object rest key')
				}
				excluded << key.to_property_key(mut vm)!
			}
			result = Value.from_object(copy_object_excluding_keys(mut vm, left, excluded)!)
		}
		.new_regexp {
			pattern := left.as_string().utf16
			flags := right.as_string().utf16
			if executable.mapped {
				literal := executable.lazy_regexp_literal(instruction.lhs.index(), pattern, flags)
				result = Value.from_object(create_regexp_object_from_literal(mut vm, pattern, flags, literal))
			} else if template := executable.regexp_literal_engine(instruction.lhs.index()) {
				result = Value.from_object(create_regexp_object_with_engine(mut vm, pattern, flags,
					template))
			} else {
				result = Value.from_object(create_regexp_object(mut vm, pattern, flags)!)
			}
		}
		.set_object_literal_prototype {
			if right.is_object() || right.is_null() {
				mut object := left.as_object()
				prototype := if right.is_object() { ?&Object(right.as_object()) } else { none }
				if !object.internal_set_prototype_of(prototype) {
					return vm.throw_error_type(.type_error, .object_set_prototype_of_returned_false)
				}
			}
		}
		.new_class_method {
			prefix := if right.as_double() == 1 {
				?string('get')
			} else if right.as_double() == 2 {
				?string('set')
			} else {
				none
			}
			result = Value.from_object(create_ecmascript_function(mut vm, executable, instruction.identifier, false, make_function_name(left.to_property_key(mut vm)!, prefix), false)!)
		}
		.new_class {
			result = create_base_class(mut vm, executable, instruction.identifier, left, right, source, instruction.strict)!
		}
		.define_class_method {
			define_class_method(mut vm, left, right, source, instruction.identifier, instruction.strict)!
		}
		.super_construct_with_array {
			argument_values := create_argument_list_from_array_like(mut vm, right)!
			result = construct_super(mut vm, left, argument_values)!
		}
		.call_with_array, .construct_with_array {
			argument_values := create_argument_list_from_array_like(mut vm, source)!
			result = if instruction.op == .construct_with_array {
				Value.from_object(construct(mut vm, left, argument_values, none)!)
			} else {
				call(mut vm, left, right, argument_values)!
			}
		}
		.delete_property {
			// ToObject precedes ToPropertyKey for DeleteByValue as well.
			if left.is_nullish() {
				return vm.throw_error_type(.type_error, .to_object_null_or_undefined)
			}
			key := right.to_property_key(mut vm)!
			result =
				Value.from_bool(Reference.for_value(left, key, none, instruction.strict).delete_(mut vm)!)
		}
		.delete_binding {
			// SlowPaths.cpp::asm_slow_path_delete_variable.
			if retain_bound_call_environments { vm.expose_current_call_environment() }
			reference := vm.resolve_binding_in_frame(executable.get_identifier(instruction.identifier),
				instruction.strict, none)!
			result = Value.from_bool(reference.delete_(mut vm)!)
		}
		.add, .sub, .mul, .div, .mod_, .exp {
			// AsmInterpreter's Number fast paths: no operand needs coercion.
			result = if left.is_number() && right.is_number() {
				Value.from_f64(number_binary_operation(left.as_double(), right.as_double(), instruction.op))
			} else if instruction.op == .add {
				add(mut vm, left, right)!
			} else {
				numeric_binary_operation(mut vm, left, right, instruction.op)!
			}
		}
		.loose_equals {
			result = Value.from_bool(is_loosely_equal(mut vm, left, right)!)
		}
		.loose_inequals {
			result = Value.from_bool(!is_loosely_equal(mut vm, left, right)!)
		}
		.in_op {
			// SlowPaths.cpp::asm_slow_path_in.
			result = in_operator(mut vm, left, right)!
		}
		.instance_of {
			// SlowPaths.cpp::asm_slow_path_instance_of.
			result = instance_of(mut vm, left, right)!
		}
		.less_than, .less_than_equals, .greater_than, .greater_than_equals {
			comparison := if left.is_number() && right.is_number() {
				compare_numbers(left.as_double(), right.as_double())
			} else {
				compare_primitive_values(mut vm, left, right)!
			}
			result = Value.from_bool(match instruction.op {
				.less_than { comparison == .less }
				.less_than_equals { comparison in [.less, .equal] }
				.greater_than { comparison == .greater }
				else { comparison in [.greater, .equal] }
			})
		}
		.bitwise_and, .bitwise_or, .bitwise_xor, .left_shift, .right_shift, .unsigned_right_shift {
			result = if left.is_number() && right.is_number() {
				bits := number_bitwise_operation(number_to_i32(left.as_double()),
					number_to_i32(right.as_double()), instruction.op)
				if instruction.op == .unsigned_right_shift {
					Value.from_f64(f64(u32(bits)))
				} else {
					Value.from_i32(bits)
				}
			} else {
				match instruction.op {
					.bitwise_and { bitwise_and(mut vm, left, right)! }
					.bitwise_or { bitwise_or(mut vm, left, right)! }
					.bitwise_xor { bitwise_xor(mut vm, left, right)! }
					.left_shift { left_shift(mut vm, left, right)! }
					.right_shift { right_shift(mut vm, left, right)! }
					else { unsigned_right_shift(mut vm, left, right)! }
				}
			}
		}
		.unary_plus {
			result = left.to_number(mut vm)!
		}
		.unary_minus {
			result = unary_minus(mut vm, left)!
		}
		.to_numeric {
			result = left.to_numeric(mut vm)!
		}
		.increment, .decrement {
			// Interpreter/SlowPaths.cpp::{increment,decrement}; the generator
			// preserves the numeric old value separately for postfix updates.
			numeric := if left.is_number() { left } else { left.to_numeric(mut vm)! }
			step := if instruction.op == .increment { 1 } else { -1 }
			result = if numeric.is_number() {
				Value.from_f64(numeric.as_double() + step)
			} else {
				Value.from_bigint(BigInt.create(numeric.as_bigint().big_integer +
					big.integer_from_int(step)))
			}
		}
		.bitwise_not {
			result = bitwise_not(mut vm, left)!
		}
		.get_binding_reference {
			result = vm.resolve_bytecode_binding_reference(instruction, executable)!
		}
		.read_binding_reference, .put_binding_reference {
			result = vm.access_bytecode_binding_reference(instruction, executable, left, right)!
		}
		.create_mutable_binding, .create_immutable_binding {
			vm.execute_binding_creation(frame, instruction, executable)!
		}
		.get_import_meta {
			if vm.get_active_script_or_module().kind != .module {
				return vm.throw_error(.internal_error, 'ImportMeta requires an active module')
			}
			result = Value.from_object(vm.get_import_meta())
		}
		.jump {
			next = instruction.target
		}
		.throw_op {
			return throw_completion(left)
		}
		.catch_op {
			result = vm.reg(register_exception)
			if result.is_special_empty_value() { return error('Catch without an exception') }
			vm.set_reg(register_exception, js_special_empty_value())
		}
	}

	if instruction.dispatch_writes_operand() {
		if checked_interpreter_operands {
			frame.values[instruction.dst.slot(executable, frame.argument_count, true)!] = result
		} else {
			unsafe {
				mut values := &Value(frame.values.data)
				destination := if slots != nil {
					u32(slots.dst)
				} else {
					instruction.dst.validated_slot(executable)
				}
				values[destination] = result
			}
		}
	}
	return next
}

// The dispatch loop's handler for each opcode, from one table lookup: V lowers
// a match on the opcode itself to a long compare chain.
enum InlineHandler as u8 {
	slow
	mov
	jump
	branch
	number_binary
	number_bitwise
	increment
	to_numeric
	nop
	property_read
	call
	binding_read
	property_write
	callee_read
	binding_write
	this_read
	property_membership
	strict_equality
	logical_not
	argument
	nullish_branch
	return_value
	literal_allocation
	sync_iterator_advance
	function_body_entry
	loose_equality
	binding_creation
	typeof_value
	literal_definition
	binding_reference
}

const slow_handlers_by_opcode = []u8{len: opcode_count}
const inline_handlers_by_opcode = compute_inline_handlers()

fn compute_inline_handlers() []u8 {
	// Same-binary control `VOX_LIBJS_SLOW_CALLING_DISPATCH`: the operations
	// that call out (property reads and writes, calls, binding and callee
	// reads) take execute_instruction() while the other inline handlers stay.
	// Their code remains in the loop, so this measures their dynamic effect.
	slow_calling_dispatch := os.getenv('VOX_LIBJS_SLOW_CALLING_DISPATCH') != ''
	// VOX_LIBJS_SLOW_DISPATCH and checked operands (inline_interpreter_dispatch)
	// send every instruction to execute_instruction(): leave the table all slow.
	if os.getenv('VOX_LIBJS_SLOW_DISPATCH') != '' || os.getenv('VOX_LIBJS_CHECKED_OPERANDS') != '' {
		return slow_handlers_by_opcode
	}
	mut handlers := []u8{len: opcode_count}
	for index in 0 .. handlers.len {
		op := unsafe { OpCode(index) }
		handlers[index] = u8(match op {
			.mov { InlineHandler.mov }
			.jump { InlineHandler.jump }
			.jump_if_false, .jump_if_true { InlineHandler.branch }
			.jump_if_nullish { InlineHandler.nullish_branch }
			.get_argument { InlineHandler.argument }
			.end { InlineHandler.return_value }
			.add, .sub, .mul, .less_than, .less_than_equals, .greater_than, .greater_than_equals {
				InlineHandler.number_binary
			}
			.strict_equals, .strict_inequals { InlineHandler.strict_equality }
			.loose_equals, .loose_inequals {
				if inline_loose_equality {
					InlineHandler.loose_equality
				} else {
					InlineHandler.slow
				}
			}
			.not_op { InlineHandler.logical_not }
			.typeof_op {
				if direct_typeof_dispatch { InlineHandler.typeof_value } else { InlineHandler.slow }
			}
			.bitwise_and, .bitwise_or, .bitwise_xor, .left_shift, .right_shift,
			.unsigned_right_shift {
				InlineHandler.number_bitwise
			}
			.increment, .decrement { InlineHandler.increment }
			.to_numeric { InlineHandler.to_numeric }
			.nop { InlineHandler.nop }
			.new_object, .new_array {
				if direct_literal_allocations {
					InlineHandler.literal_allocation
				} else {
					InlineHandler.slow
				}
			}
			.define_property {
				if direct_literal_definitions && !slow_calling_dispatch {
					InlineHandler.literal_definition
				} else {
					InlineHandler.slow
				}
			}
			.new_function, .new_function_with_name {
				if direct_function_allocations {
					InlineHandler.literal_allocation
				} else {
					InlineHandler.slow
				}
			}
			.get_property { InlineHandler.property_read }
			.call { InlineHandler.call }
			.get_binding { InlineHandler.binding_read }
			.put_property { InlineHandler.property_write }
			.get_callee_and_this { InlineHandler.callee_read }
			.set_binding, .initialize_binding {
				if direct_binding_write_dispatch {
					InlineHandler.binding_write
				} else {
					InlineHandler.slow
				}
			}
			.set_variable {
				if direct_variable_write_dispatch {
					InlineHandler.binding_write
				} else {
					InlineHandler.slow
				}
			}
			.create_mutable_binding, .create_immutable_binding {
				if direct_binding_creation_dispatch && !slow_calling_dispatch {
					InlineHandler.binding_creation
				} else {
					InlineHandler.slow
				}
			}
			.get_binding_reference, .read_binding_reference, .put_binding_reference {
				if direct_binding_reference_dispatch && !slow_calling_dispatch {
					InlineHandler.binding_reference
				} else {
					InlineHandler.slow
				}
			}
			.resolve_this_binding {
				if direct_this_dispatch { InlineHandler.this_read } else { InlineHandler.slow }
			}
			.in_op {
				if direct_in_dispatch {
					InlineHandler.property_membership
				} else {
					InlineHandler.slow
				}
			}
			.sync_iterator_next, .sync_iterator_step_value {
				if direct_sync_iterator_dispatch && !slow_calling_dispatch {
					InlineHandler.sync_iterator_advance
				} else {
					InlineHandler.slow
				}
			}
			.enter_function_body {
				if direct_function_body_entry && !slow_calling_dispatch {
					InlineHandler.function_body_entry
				} else {
					InlineHandler.slow
				}
			}
			else { InlineHandler.slow }
		})
		if slow_calling_dispatch && handlers[index] >= u8(InlineHandler.property_read)
			&& handlers[index] < u8(InlineHandler.strict_equality) {
			handlers[index] = u8(InlineHandler.slow)
		}
	}
	return handlers
}

// SlowPaths.cpp::asm_slow_path_put_by_value and PropertyAccess.h's PutKind::Normal.
// Reject a nullish base before ToPropertyKey can execute author code.
fn (mut vm VM) execute_normal_property_write(instruction &Instruction, executable &Executable, left Value, right Value, source Value) ! {
	if left.is_nullish() {
		name := if right.is_string() { right.as_string().str() } else { right.str() }
		if instruction.strict {
			return vm.throw_error_type(.type_error, .reference_nullish_set_property, name, left.str())
		}
		return vm.throw_error_type(.type_error, .to_object_null_or_undefined_with_property, name,
			left.str())
	}
	return vm.execute_property_write(instruction, executable, left, right, source)
}

// put_property after the nullish-base check: ToPropertyKey, then the hinted
// store or Reference/[[Set]].
fn (mut vm VM) execute_property_write(instruction &Instruction, executable &Executable, left Value, right Value, source Value) ! {
	key := vm.operand_property_key(instruction.rhs, right)!
	hint := executable.property_hint(vm.current_context().program_counter)
	if left.is_object() {
		object := left.as_object()
		if unsafe { *hint } == property_hint_adding {
			if object.hinted_add(key, source, hint) { return }
		} else if object.hinted_set(key, source, hint) {
			return
		}
	}
	Reference.for_value(left, key, none, instruction.strict).put_value(mut vm, source)!
}

// The property_write inline handler's body, shared with the mov fusion. The
// caller has checked that the base is an object and the key and source
// operands are initialized. Returns the next PC; a handled throw returns the
// resume PC that handle_exception installed.
@[inline]
fn (mut vm VM) execute_property_write_inline(mut frame ExecutionContext, instruction &Instruction,
	executable &Executable, left Value, right Value, source Value, pc u32, frame_activity &NativeCodeActivity) !u32 {
	if interpreted_shaped_property_writes && !convert_constant_keys && use_direct_accessor_dispatch()
		&& write_shaped_property(mut vm, executable, pc, unsafe { &Object(left.bits) }, right, source) {
		$if test { if property_hint_diagnostics { property_hint_hits++ } }
		mut activity := vm.dispatch_activity(frame_activity)
		if activity != unsafe { nil } { activity.interpreted_shaped_property_stores++ }
		return pc + 1
	}
	frame.program_counter = pc
	vm.execute_property_write(instruction, executable, left, right, source) or {
		if !is_throw_completion(err) { return err }
		if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
			return frame.program_counter
		}
		return err
	}
	return frame.program_counter + 1
}

// Same-binary control: check every operand slot again while dispatching.
const checked_interpreter_operands = os.getenv('VOX_LIBJS_CHECKED_OPERANDS') != ''
const direct_interpreted_moves = os.getenv('VOX_LIBJS_DIRECT_INTERPRETED_MOVES') != '0'
	&& !checked_interpreter_operands
const separate_equality_branch = os.getenv('VOX_LIBJS_SEPARATE_EQUALITY_BRANCH') == '1'
const interpreted_move_pairs = os.getenv('VOX_LIBJS_INTERPRETED_MOVE_PAIRS') != '0'

// Same-binary control `VOX_LIBJS_SLOW_DISPATCH`: send every instruction
// through execute_instruction(). Checked operands always take that path.
const inline_interpreter_dispatch = os.getenv('VOX_LIBJS_SLOW_DISPATCH') == ''
	&& !checked_interpreter_operands
const enter_every_frame_heap = os.getenv('VOX_LIBJS_ENTER_EVERY_FRAME_HEAP') == '1'
const direct_executable_entry = os.getenv('VOX_LIBJS_DIRECT_EXECUTABLE_ENTRY') != '0'
const inline_tagged_strict_equality = os.getenv('VOX_LIBJS_INLINE_TAGGED_STRICT_EQUALITY') != '0'
const inline_loose_equality = os.getenv('VOX_LIBJS_INLINE_LOOSE_EQUALITY') != '0'
const interpreted_tagged_integer_arithmetic = os.getenv('VOX_LIBJS_INTERPRETED_TAGGED_INTEGER_ARITHMETIC') != '0'
const interpreted_tagged_bitwise = os.getenv('VOX_LIBJS_INTERPRETED_TAGGED_BITWISE') != '0'
const interpreted_packed_index_reads = os.getenv('VOX_LIBJS_INTERPRETED_PACKED_INDEX_READS') != '0'
const inline_interpreted_binding_hints = os.getenv('VOX_LIBJS_INLINE_INTERPRETED_BINDING_HINTS') != '0'
const inline_interpreted_shaped_reads = os.getenv('VOX_LIBJS_INLINE_INTERPRETED_SHAPED_READS') != '0'
const interpreted_call_argument_spans = os.getenv('VOX_LIBJS_INTERPRETED_CALL_ARGUMENT_SPANS') != '0'

// Diagnostics and tier lifetime cannot change during execution. Reuse the
// compact frame's counters unless measuring the per-operation lookup.
const cache_dispatch_activity = os.getenv('VOX_LIBJS_CACHE_DISPATCH_ACTIVITY') != '0'

@[inline]
fn (mut vm VM) dispatch_activity(cached &NativeCodeActivity) &NativeCodeActivity {
	if cache_dispatch_activity { return unsafe { cached } }
	if mut tier := vm.native_tier {
		if tier.diagnostics { return &tier.activity }
	}
	return unsafe { nil }
}

// Interpreter/Interpreter.cpp::VM::run_executable, with a V dispatch loop in
// place of the generated assembly interpreter. Ordinary calls allocate their
// own checked frames; upstream inline-call frames remain untranslated.
pub fn (mut vm VM) run_executable(mut frame ExecutionContext, executable &Executable, entry_point u32, limits ExecutionLimits) !Value {
	layout_vouched := vm.validate_execution(executable, frame.argument_count)!
	$if test {
		vm.profile_executable_for_testing(executable, &frame)
	}
	if entry_point >= executable.bytecode_length { return error('Entry point out of range') }
	required := u64(executable.registers_and_locals_count) + u64(executable.constants.len) +
		frame.argument_count
	if u64(frame.values.len) != required {
		return error('Frame does not match executable value layout')
	}
	if frame.caller_frame != none { return error('Inline calls are not translated yet') }
	context_count := vm.execution_context_stack_.len
	top := if context_count == 0 {
		unsafe { nil }
	} else if direct_executable_entry {
		// The stack is owned by this VM and the last index is in bounds.
		unsafe { (&voidptr(vm.execution_context_stack_.data))[context_count - 1] }
	} else {
		voidptr(vm.execution_context_stack_.last())
	}
	if top != voidptr(&frame) {
		return error('Executable frame must be pushed on the VM context stack')
	}
	previous_context := vm.running_execution_context_
	previous_environment := frame.lexical_environment
	previous_private_environment := frame.private_environment
	previous_scope_depth := frame.lexical_scope_depth
	if !frame.async_resuming && !frame.generator_resuming { frame.lexical_scope_depth = 0 }
	own_budget := vm.run_executable_depth == 0 && vm.external_budget_depth == 0
	previous_budget := vm.instruction_budget
	previous_budget_active := vm.instruction_budget_active
	previous_budget_error := vm.instruction_budget_error
	if own_budget {
		vm.instruction_budget_error = none
		vm.instruction_budget = limits.max_instructions
		vm.instruction_budget_active = limits.max_instructions != 0
	}
	vm.running_execution_context_ = &frame
	vm.run_executable_depth++
	// The outer bytecode entry keeps the collected heap active through its
	// nested calls and the promise checkpoint it runs while unwinding.
	js_heap_entered := if vm.run_executable_depth == 1 || enter_every_frame_heap {
		platform.js_heap_enter()
	} else {
		0
	}
	frame.executable = executable
	frame.program_counter = entry_point
	// `required` covers the reserved registers of every compiled body; other
	// layouts keep the checked register accessors.
	if frame.values.len >= int(reserved_register_count) {
		unsafe {
			mut registers := &Value(frame.values.data)
			empty := if direct_executable_entry {
				Value{ bits: voidptr(value_empty_bits) }
			} else {
				js_special_empty_value()
			}
			registers[register_exception] = empty
			registers[register_return_value] = empty
			uninitialized_this := if direct_executable_entry {
				u64(registers[register_this_value].bits) == value_empty_bits
			} else {
				registers[register_this_value].is_special_empty_value()
			}
			if uninitialized_this {
				registers[register_this_value] = frame.this_value or { empty }
			}
		}
	} else {
		vm.set_reg(register_exception, js_special_empty_value())
		vm.set_reg(register_return_value, js_special_empty_value())
		if vm.reg(register_this_value).is_special_empty_value() {
			vm.set_reg(register_this_value, frame.this_value or { js_special_empty_value() })
		}
	}
	defer {
		if vm.run_executable_depth == 1 && vm.external_budget_depth == 0 && !vm.is_executing_module() {
			vm.run_queued_promise_jobs()
			vm.finish_execution_generation()
		}
		frame.lexical_environment = previous_environment
		frame.private_environment = previous_private_environment
		frame.lexical_scope_depth = previous_scope_depth
		vm.run_executable_depth--
		if js_heap_entered != 0 { platform.js_heap_leave(js_heap_entered) }
		vm.running_execution_context_ = previous_context
		if own_budget {
			vm.instruction_budget_error = previous_budget_error
			vm.instruction_budget = previous_budget
			vm.instruction_budget_active = previous_budget_active
		}
	}
	mut startup_work := NativeStartupWork{}
	defer {
		if startup_work.tier != unsafe { nil } {
			vm.finish_native_startup_work(startup_work, executable)
		}
	}
	if mut tier := vm.native_tier {
		native_entry := vm.native_entry_for_execution(mut tier, executable)
		startup_work = vm.begin_native_startup_work(tier)
		if entry := native_entry {
			mut fast_steps := &u64(unsafe { nil })
			if tier.diagnostics {
				tier.activity.entries++
				fast_steps = &tier.activity.fast_steps
			}
			return vm.invoke_native_entry(entry, executable, fast_steps, layout_vouched)
		}
	}
	if executable.bytecode_length > u32(executable.instructions.len) {
		return error('Bytecode length exceeds the instruction stream')
	}
	instructions := unsafe { &Instruction(executable.instructions.data) }
	// Every validated slot is less than the frame length. Wide frames use
	// execute_instruction(), which resolves full-width slots directly.
	slots := if !inline_interpreter_dispatch || required > compact_operand_slot_count {
		unsafe { &OperandSlots(nil) }
	} else if layout_vouched && executable.operand_slots.len == executable.instructions.len {
		unsafe { &OperandSlots(executable.operand_slots.data) }
	} else {
		executable.operand_slots_for(executable.operand_bases())
	}
	handlers := if slots == unsafe { nil } {
		slow_handlers_by_opcode
	} else {
		inline_handlers_by_opcode
	}
	// Pure handlers keep their position here. Publish it before any action
	// that can reenter the VM or inspect the frame, including a budget error.
	bytecode_length := executable.bytecode_length
	// Frame completion returns the bytecode length, even when it saves a
	// different resume PC. Only inspect the opcode at that boundary.
	completion_boundary := if filter_bytecode_completion_checks { bytecode_length } else { u32(0) }
	// A running bytecode frame prevents reentrant entries from installing a
	// different budget. Its remaining count stays live for native callbacks.
	budget_active := vm.instruction_budget_active
	// Direct handlers do not expose the frame or replace its value storage.
	// Reload after a call, slow instruction, or handled exception before
	// dispatch resumes. Hosts can replace the buffer through an exposed frame.
	mut values := unsafe { &Value(frame.values.data) }
	pair_moves := interpreted_move_pairs && direct_interpreted_moves && slots != unsafe { nil }
	move_pair_tag := if pair_moves { u32(compact_move_pair_tag) } else { u32(0x10000) }
	mut frame_activity := unsafe { &NativeCodeActivity(nil) }
	if slots != unsafe { nil } {
		if mut tier := vm.native_tier {
			if tier.diagnostics {
				tier.activity.interpreted_cached_value_frames++
				frame_activity = &tier.activity
			}
		}
	}
	// Compare the tagged sentinel in the dispatch loop so split C builds can
	// keep operands in registers across checks. Empty operands still go through
	// execute_instruction() to raise the existing error.
	mut pc := entry_point
	for pc < bytecode_length {
		// consume_execution_budget(), with its call only for an exhausted budget.
		if budget_active {
			if vm.instruction_budget != 0 {
				vm.instruction_budget--
			} else {
				frame.program_counter = pc
				vm.consume_execution_budget()!
			}
		}
		// The loop condition and the check above bound the index.
		instruction := unsafe { &instructions[pc] }
		$if test {
			record_dispatched_opcode(instruction.op)
		}
		if instruction.op == .mov && direct_interpreted_moves && slots != unsafe { nil } {
			// A move touches only frame storage. Dispatch it without reading the
			// handler table. Empty operands still use the VM's error path.
			slot := unsafe { &slots[pc] }
			value := unsafe { values[slot.lhs] }
			if u64(value.bits) != value_empty_bits {
				unsafe { values[slot.dst] = value }
				pc++
				// Read the second source after committing the first write. If
				// the budget or operand fails, dispatch the second PC normally.
				mut consumer_destination := u32(slot.dst)
				if u32(slot.src) == move_pair_tag && pc < bytecode_length && unsafe { instructions[pc].op == .mov }
					&& (!budget_active || vm.instruction_budget != 0) {
					second := unsafe { &slots[pc] }
					second_value := unsafe { values[second.lhs] }
					if u64(second_value.bits) != value_empty_bits {
						if budget_active { vm.instruction_budget-- }
						unsafe { values[second.dst] = second_value }
						if frame_activity != unsafe { nil } { frame_activity.interpreted_move_pairs++ }
						consumer_destination = u32(second.dst)
						pc++
					}
				}
				// The next instruction consumes the last moved value: run it in
				// this dispatch, charging its budget first. Anything ineligible
				// is left for the ordinary dispatch.
				if use_move_consumer_fusion() && pc < bytecode_length {
					next_op := unsafe { instructions[pc].op }
					if next_op == .define_property || next_op == .put_property {
						next_slot := unsafe { &slots[pc] }
						if u32(next_slot.src) == consumer_destination {
							if next_op == .define_property {
								if handlers[int(next_op)] == u8(InlineHandler.literal_definition) {
									vm.charge_fused_instruction(mut frame, pc, budget_active)!
									frame.program_counter = pc
									mut activity := vm.dispatch_activity(frame_activity)
									if activity != unsafe { nil } { activity.interpreted_literal_definition_steps++ }
									next := vm.define_literal_from_compact_slots(frame, unsafe { &instructions[pc] },
										next_slot) or {
										if !is_throw_completion(err) { return err }
										if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
											pc = frame.program_counter
											values = unsafe { &Value(frame.values.data) }
											continue
										}
										return err
									}
									values = unsafe { &Value(frame.values.data) }
									pc = next
									continue
								}
							} else if handlers[int(next_op)] == u8(InlineHandler.property_write) {
								left := unsafe { values[next_slot.lhs] }
								right := unsafe { values[next_slot.rhs] }
								source := unsafe { values[next_slot.src] }
								if left.is_object() && u64(right.bits) != value_empty_bits
									&& u64(source.bits) != value_empty_bits {
									vm.charge_fused_instruction(mut frame, pc, budget_active)!
									next := vm.execute_property_write_inline(mut frame, unsafe { &instructions[pc] },
										executable, left, right, source, pc, frame_activity) or { return err }
									values = unsafe { &Value(frame.values.data) }
									pc = next
									continue
								}
							}
						}
					}
				}
				continue
			}
		}
		// AsmInterpreter handlers for operations that cannot throw or call out.
		// execute_instruction() still handles every other case, including an
		// uninitialized operand, so its prologue and long opcode chain are
		// skipped only for these steps.
		handler := unsafe { InlineHandler(handlers[int(instruction.op)]) }
		if handler != .slow {
			slot := unsafe { &slots[pc] }
			match handler {
				.mov {
					value := unsafe { values[slot.lhs] }
					if u64(value.bits) != value_empty_bits {
						unsafe {
							values[slot.dst] = value
						}
						pc++
						continue
					}
				}
				.jump {
					pc = instruction.target
					continue
				}
				.argument {
					value := if instruction.identifier < frame.argument_count {
						unsafe { values[frame.arguments_offset() + int(instruction.identifier)] }
					} else {
						Value{}
					}
					unsafe { values[slot.dst] = value }
					pc++
					continue
				}
				.nullish_branch {
					value := unsafe { values[slot.lhs] }
					if u64(value.bits) != value_empty_bits {
						pc = if u64(value.bits) & ~value_null_bits == 0 {
							instruction.target
						} else {
							pc + 1
						}
						continue
					}
				}
				.return_value {
					value := unsafe { values[slot.lhs] }
					if u64(value.bits) != value_empty_bits {
						unsafe {
							values[register_return_value] = value
							values[register_exception] = js_special_empty_value()
						}
						frame.program_counter = bytecode_length
						return value
					}
				}
				.branch {
					value := unsafe { values[slot.lhs] }
					bits := u64(value.bits)
					if bits != value_empty_bits {
						// Of the low-page immediates, only true is truthy.
						condition := if bits < value_cell_min {
							bits == value_true_bits
						} else {
							value.to_boolean()
						}
						if condition == (instruction.op == .jump_if_true) {
							pc = instruction.target
						} else {
							pc++
						}
						continue
					}
				}
				.number_binary {
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					if interpreted_tagged_integer_arithmetic
						&& (u64(left.bits) & u64(right.bits)) >= value_i32_tag {
						result := tagged_integer_binary(i32(u32(u64(left.bits))), i32(u32(u64(right.bits))),
							instruction.op)
						mut activity := vm.dispatch_activity(frame_activity)
						if activity != unsafe { nil } { activity.interpreted_tagged_integer_steps++ }
						unsafe { values[slot.dst] = result }
						pc++
						if use_compare_branch_fusion() && instruction.op == .less_than && pc < bytecode_length {
							following := unsafe { &instructions[pc] }
							if following.op == .jump_if_false && following.lhs.raw == instruction.dst.raw {
								vm.charge_fused_instruction(mut frame, pc, budget_active)!
								pc = if result.to_boolean() { pc + 1 } else { following.target }
							}
						}
						continue
					}
					if left.is_number() && right.is_number() {
						x, y := left.as_double(), right.as_double()
						result := match instruction.op {
							.add { Value.from_f64(x + y) }
							.sub { Value.from_f64(x - y) }
							.mul { Value.from_f64(x * y) }
							.less_than { Value.from_bool(x < y) }
							.less_than_equals { Value.from_bool(x <= y) }
							.greater_than { Value.from_bool(x > y) }
							else { Value.from_bool(x >= y) }
						}
						unsafe {
							values[slot.dst] = result
						}
						pc++
						if use_compare_branch_fusion() && instruction.op == .less_than && pc < bytecode_length {
							following := unsafe { &instructions[pc] }
							if following.op == .jump_if_false && following.lhs.raw == instruction.dst.raw {
								vm.charge_fused_instruction(mut frame, pc, budget_active)!
								pc = if result.to_boolean() { pc + 1 } else { following.target }
							}
						}
						continue
					}
					if direct_addition_dispatch && instruction.op == .add
						&& u64(left.bits) != value_empty_bits && u64(right.bits) != value_empty_bits {
						frame.program_counter = pc
						mut activity := vm.dispatch_activity(frame_activity)
						if activity != unsafe { nil } { activity.interpreted_addition_steps++ }
						result := add(mut vm, left, right) or {
							if !is_throw_completion(err) { return err }
							if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
								pc = frame.program_counter
								values = unsafe { &Value(frame.values.data) }
								continue
							}
							return err
						}
						values = unsafe { &Value(frame.values.data) }
						unsafe { values[slot.dst] = result }
						pc++
						continue
					}
				}
				.logical_not {
					value := unsafe { values[slot.lhs] }
					if u64(value.bits) != value_empty_bits {
						unsafe {
							values[slot.dst] = Value.from_bool(!value.to_boolean())
						}
						pc++
						continue
					}
				}
				.typeof_value {
					value := unsafe { values[slot.lhs] }
					if u64(value.bits) != value_empty_bits {
						unsafe { values[slot.dst] = vm.cached_typeof(value) }
						mut activity := vm.dispatch_activity(frame_activity)
						if activity != unsafe { nil } { activity.interpreted_typeof_steps++ }
						pc++
						continue
					}
				}
				.strict_equality {
					// 7.2.15 IsStrictlyEqual: Numbers by value, different types
					// unequal, and undefined, null, Booleans, Symbols and Objects
					// by payload. Strings and BigInts compare their contents.
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					if u64(left.bits) != value_empty_bits && u64(right.bits) != value_empty_bits {
						mut known := true
						mut equal := false
						left_bits, right_bits := u64(left.bits), u64(right.bits)
						if inline_tagged_strict_equality && (left_bits < value_cell_min
							|| right_bits < value_cell_min || (left_bits & right_bits) >= value_i32_tag) {
							equal = left_bits == right_bits
							mut activity := vm.dispatch_activity(frame_activity)
							if activity != unsafe { nil } { activity.interpreted_tagged_strict_equality_steps++ }
						} else if direct_strict_value_equality && inline_tagged_strict_equality {
							equal = strict_equal_cells_or_numbers(left, right)
							mut activity := vm.dispatch_activity(frame_activity)
							if activity != unsafe { nil } { activity.interpreted_direct_strict_equality_steps++ }
						} else if left.is_number() && right.is_number() {
							equal = left.as_double() == right.as_double()
						} else if left.tag() != right.tag() {
							equal = false
						} else if left.tag() == .undefined || left.tag() == .null {
							equal = true
						} else if left.tag() == .boolean {
							equal = left.as_bool() == right.as_bool()
						} else if left.tag() == .object || left.tag() == .symbol {
							equal = left.cell() == right.cell()
						} else if left.tag() == .string {
							if left.cell() == right.cell() {
								equal = true
							} else if left.as_string().utf16.len() != right.as_string().utf16.len() {
								equal = false
							} else {
								known = false
							}
						} else {
							known = false
						}
						if known {
							condition := equal == (instruction.op == .strict_equals)
							unsafe { values[slot.dst] = Value.from_bool(condition) }
							pc++
							// The comparison is committed even if the next instruction
							// exhausts the budget. A direct entry at the branch still
							// reads its own operand through the normal handler.
							if !separate_equality_branch && pc < bytecode_length
								&& (!budget_active || vm.instruction_budget != 0) {
								branch := unsafe { &instructions[pc] }
								if branch.op in [.jump_if_true, .jump_if_false]
									&& unsafe { slots[pc].lhs == slot.dst } {
									if budget_active { vm.instruction_budget-- }
									if frame_activity != unsafe { nil } { frame_activity.interpreted_equality_branches++ }
									pc = if condition == (branch.op == .jump_if_true) { branch.target } else { pc + 1 }
								}
							}
							continue
						}
					}
				}
				.loose_equality {
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					if !left.is_special_empty_value() && !right.is_special_empty_value() {
						left_nullish, right_nullish := left.is_nullish(), right.is_nullish()
						equal := if left_nullish || right_nullish {
							// The VM resolves nullish operands before any author coercion.
							mut activity := vm.dispatch_activity(frame_activity)
							if activity != unsafe { nil } { activity.interpreted_loose_nullish_steps++ }
							left_nullish && right_nullish
						} else {
							frame.program_counter = pc
							result := is_loosely_equal(mut vm, left, right) or {
								if !is_throw_completion(err) { return err }
								if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
									pc = frame.program_counter
									values = unsafe { &Value(frame.values.data) }
									continue
								}
								return err
							}
							// Coercion may run author code and expose the frame.
							values = unsafe { &Value(frame.values.data) }
							result
						}
						unsafe { values[slot.dst] = Value.from_bool(equal == (instruction.op == .loose_equals)) }
						pc++
						continue
					}
				}
				.number_bitwise {
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					if interpreted_tagged_bitwise && (u64(left.bits) & u64(right.bits)) >= value_i32_tag {
						bits := number_bitwise_operation(i32(u32(u64(left.bits))),
							i32(u32(u64(right.bits))), instruction.op)
						// Only an unsigned result with its high bit set needs a double.
						result := if instruction.op == .unsigned_right_shift && bits < 0 {
							value_from_double(f64(u32(bits)))
						} else {
							Value.from_i32(bits)
						}
						mut activity := vm.dispatch_activity(frame_activity)
						if activity != unsafe { nil } { activity.interpreted_tagged_bitwise_steps++ }
						unsafe { values[slot.dst] = result }
						pc++
						continue
					}
					if left.is_number() && right.is_number() {
						bits := number_bitwise_operation(number_to_i32(left.as_double()),
							number_to_i32(right.as_double()), instruction.op)
						result := if instruction.op == .unsigned_right_shift {
							Value.from_f64(f64(u32(bits)))
						} else {
							Value.from_i32(bits)
						}
						unsafe {
							values[slot.dst] = result
						}
						pc++
						continue
					}
				}
				.increment {
					value := unsafe { values[slot.lhs] }
					if interpreted_tagged_integer_arithmetic && value.is_int32() {
						step := if instruction.op == .increment { i64(1) } else { i64(-1) }
						result := value_from_exact_integer(i64(i32(u32(u64(value.bits)))) + step)
						mut activity := vm.dispatch_activity(frame_activity)
						if activity != unsafe { nil } { activity.interpreted_tagged_integer_steps++ }
						unsafe { values[slot.dst] = result }
						pc++
						if use_increment_jump_fusion() && pc < bytecode_length && unsafe { instructions[pc].op } == .jump {
							vm.charge_fused_instruction(mut frame, pc, budget_active)!
							pc = unsafe { instructions[pc].target }
						}
						continue
					}
					if value.is_number() {
						step := if instruction.op == .increment { 1.0 } else { -1.0 }
						unsafe {
							values[slot.dst] = Value.from_f64(value.as_double() + step)
						}
						pc++
						if use_increment_jump_fusion() && pc < bytecode_length && unsafe { instructions[pc].op } == .jump {
							vm.charge_fused_instruction(mut frame, pc, budget_active)!
							pc = unsafe { instructions[pc].target }
						}
						continue
					}
				}
				.to_numeric {
					value := unsafe { values[slot.lhs] }
					if value.is_number() {
						unsafe {
							values[slot.dst] = value
						}
						pc++
						continue
					}
				}
				.nop {
					pc++
					continue
				}
				.binding_reference {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } { activity.interpreted_binding_reference_steps++ }
					next := vm.execute_bytecode_binding_reference(mut frame, instruction, executable, slot) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					pc = next
					continue
				}
				.literal_definition {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } { activity.interpreted_literal_definition_steps++ }
					next := vm.define_literal_from_compact_slots(frame, instruction, slot) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					pc = next
					continue
				}
				.literal_allocation {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } {
						if instruction.op in [.new_function, .new_function_with_name] {
							activity.interpreted_function_allocation_steps++
						} else {
							activity.interpreted_literal_allocation_steps++
						}
					}
					vm.execute_literal_allocation(mut frame, instruction, executable, slot) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					pc++
					continue
				}
				.sync_iterator_advance {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } { activity.interpreted_iterator_advance_steps++ }
					pc = vm.execute_sync_iterator_advance(mut frame, instruction, u32(slot.lhs), u32(slot.dst)) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					continue
				}
				.function_body_entry {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } { activity.interpreted_function_body_entries++ }
					enter_function_body(mut vm, mut frame, executable, true) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					pc++
					continue
				}
				.call {
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					if u64(left.bits) != value_empty_bits && u64(right.bits) != value_empty_bits {
						frame.program_counter = pc
						// A mutable executable can change the argument vector without
						// invalidating its ordinary slots. Only use cached call spans
						// for bytecode covered by the compiler's ownership contract.
						span := if interpreted_call_argument_spans && layout_vouched && u64(slot.src) <= required {
							u32(slot.src)
						} else {
							u32(0)
						}
						if span != 0 {
							mut activity := vm.dispatch_activity(frame_activity)
							if activity != unsafe { nil } { activity.interpreted_call_argument_plans++ }
						}
						result := vm.execute_call_instruction_with_argument_slot(instruction, executable, left, right, span, 0) or {
							if !is_throw_completion(err) { return err }
							if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
								pc = frame.program_counter
								values = unsafe { &Value(frame.values.data) }
								continue
							}
							return err
						}
						values = unsafe { &Value(frame.values.data) }
						unsafe {
							values[slot.dst] = result
						}
						pc = frame.program_counter + 1
						continue
					}
				}
				.binding_read {
					hint_checked := inline_interpreted_binding_hints && instruction.target == static_binding_scope
						&& use_compact_reference_reads() && use_fast_binding_reads()
					if hint_checked {
						value := vm.inline_interpreted_binding_hint(frame, executable, instruction.identifier, pc, frame_activity)
						if u64(value.bits) != value_empty_bits {
							unsafe { values[slot.dst] = value }
							pc++
							continue
						}
					}
					frame.program_counter = pc
					result := vm.execute_binding_read(instruction, executable, hint_checked) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					unsafe {
						values[slot.dst] = result
					}
					pc = frame.program_counter + 1
					continue
				}
				.binding_write {
					value := unsafe { values[slot.lhs] }
					if u64(value.bits) != value_empty_bits {
						frame.program_counter = pc
						vm.execute_binding_write(instruction, executable, value) or {
							if !is_throw_completion(err) { return err }
							if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
								pc = frame.program_counter
								values = unsafe { &Value(frame.values.data) }
								continue
							}
							return err
						}
						values = unsafe { &Value(frame.values.data) }
						pc++
						continue
					}
				}
				.binding_creation {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } { activity.interpreted_binding_creation_steps++ }
					vm.execute_binding_creation(frame, instruction, executable) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					pc++
					continue
				}
				.this_read {
					frame.program_counter = pc
					mut activity := vm.dispatch_activity(frame_activity)
					if activity != unsafe { nil } { activity.interpreted_this_read_steps++ }
					result := vm.resolve_this_binding() or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					unsafe { values[slot.dst] = result }
					pc++
					continue
				}
				.property_membership {
					left, right := unsafe { values[slot.lhs] }, unsafe { values[slot.rhs] }
					if u64(left.bits) != value_empty_bits && u64(right.bits) != value_empty_bits {
						frame.program_counter = pc
						mut activity := vm.dispatch_activity(frame_activity)
						if activity != unsafe { nil } { activity.interpreted_in_steps++ }
						result := in_operator(mut vm, left, right) or {
							if !is_throw_completion(err) { return err }
							if vm.handle_exception(pc, thrown_value(err)) == .continue_in_this_executable {
								pc = frame.program_counter
								values = unsafe { &Value(frame.values.data) }
								continue
							}
							return err
						}
						values = unsafe { &Value(frame.values.data) }
						unsafe { values[slot.dst] = result }
						pc++
						continue
					}
				}
				.callee_read {
					hint_checked := inline_interpreted_binding_hints && instruction.target == static_binding_scope
						&& use_compact_reference_reads() && use_fast_binding_reads()
					if hint_checked {
						value := vm.inline_interpreted_binding_hint(frame, executable, instruction.identifier, pc, frame_activity)
						if u64(value.bits) != value_empty_bits {
							unsafe {
								values[slot.dst] = value
								values[slot.rhs] = js_undefined()
							}
							pc++
							continue
						}
					}
					frame.program_counter = pc
					callee, receiver := vm.execute_callee_read(instruction, executable, hint_checked) or {
						if !is_throw_completion(err) { return err }
						if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
							pc = frame.program_counter
							values = unsafe { &Value(frame.values.data) }
							continue
						}
						return err
					}
					values = unsafe { &Value(frame.values.data) }
					unsafe {
						values[slot.dst] = callee
						values[slot.rhs] = receiver
					}
					pc = frame.program_counter + 1
					continue
				}
				.property_write {
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					source := unsafe { values[slot.src] }
					// Nullish bases, uninitialized operands and non-object bases keep
					// execute_instruction()'s messages and coercions.
					if left.is_object() && u64(right.bits) != value_empty_bits && u64(source.bits) != value_empty_bits {
						next := vm.execute_property_write_inline(mut frame, instruction, executable,
							left, right, source, pc, frame_activity) or { return err }
						values = unsafe { &Value(frame.values.data) }
						pc = next
						continue
					}
				}
				.property_read {
					left := unsafe { values[slot.lhs] }
					right := unsafe { values[slot.rhs] }
					is_object := left.is_object()
					if is_object && right.is_int32() && interpreted_packed_index_reads
						&& use_compact_reference_reads() && use_direct_property_reads() {
						// Packed elements are contiguous own data properties. The
						// unsigned bound also rejects negative keys and trailing holes.
						object := unsafe { &Object(left.bits) }
						index := u32(u64(right.bits))
						shape := object.property_shape
						if shape != unsafe { nil } && shape.dense_array && u64(index) < u64(object.properties.len)
							&& voidptr(object.exotic_slots) == voidptr(empty_exotic_object_slots) {
							value := unsafe { (&Value(object.properties.data))[index] }
							if u64(value.bits) != value_empty_bits {
								record_direct_property_read()
								mut activity := vm.dispatch_activity(frame_activity)
								if activity != unsafe { nil } {
									activity.compact_reference_reads++
									activity.interpreted_packed_index_hits++
								}
								unsafe { values[slot.dst] = value }
								pc++
								continue
							}
						}
					}
					if (is_object || left.is_string()) && u64(right.bits) != value_empty_bits {
						hint := executable.property_hint(pc)
						shaped_hint_checked := inline_interpreted_shaped_reads && is_object
							&& interpreted_shaped_string_reads && !convert_constant_keys
							&& use_compact_reference_reads() && use_primitive_property_keys() && right.is_string()
						if shaped_hint_checked {
							value := vm.interpreted_shaped_read(unsafe { &Object(left.bits) },
								unsafe { &PrimitiveString(right.bits) }, unsafe { *hint }, true)
							if u64(value.bits) != value_empty_bits {
								record_interpreted_property_string_key(instruction.rhs)
								unsafe { values[slot.dst] = value }
								pc++
								continue
							}
						}
						frame.program_counter = pc
						result := vm.execute_property_read_at(left, right, instruction.rhs, instruction.strict,
							hint, shaped_hint_checked) or {
							if !is_throw_completion(err) { return err }
							if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
								pc = frame.program_counter
								values = unsafe { &Value(frame.values.data) }
								continue
							}
							return err
						}
						// A getter may have replaced this frame's value storage.
						values = unsafe { &Value(frame.values.data) }
						unsafe {
							values[slot.dst] = result
						}
						pc = frame.program_counter + 1
						continue
					}
				}
				else {}
			}
		}
		frame.program_counter = pc
		// Share the ready table only for an immutable compiler-owned body.
		// Public executables retain the slow path's checked layout resolution.
		fallback_slots := if !resolve_slow_operands && layout_vouched && slots != unsafe { nil } {
			unsafe { &slots[pc] }
		} else {
			unsafe { &OperandSlots(nil) }
		}
		next := vm.execute_instruction(instruction, executable, fallback_slots) or {
			if !is_throw_completion(err) { return err }
			if vm.handle_exception(frame.program_counter, thrown_value(err)) == .continue_in_this_executable {
				pc = frame.program_counter
				values = unsafe { &Value(frame.values.data) }
				continue
			}
			return err
		}
		if next >= completion_boundary && instruction.op.completes_bytecode_frame() {
			frame.program_counter = next
			return vm.reg(register_return_value)
		}
		values = unsafe { &Value(frame.values.data) }
		pc = next
	}
	frame.program_counter = pc
	return vm.throw_error(.internal_error, 'Bytecode fell off the end without End')
}

// Browser events enter a callable directly, including native-only callbacks.
// Give that entire entry (and all its nested functions) one execution budget.
pub fn (mut vm VM) call_with_limits(function Value, this_value Value, arguments []Value, limits ExecutionLimits) !Value {
	outer := vm.run_executable_depth == 0 && vm.external_budget_depth == 0
	previous_budget := vm.instruction_budget
	previous_active := vm.instruction_budget_active
	previous_error := vm.instruction_budget_error
	if outer {
		vm.instruction_budget = limits.max_instructions
		vm.instruction_budget_active = limits.max_instructions != 0
		vm.instruction_budget_error = none
	}
	vm.external_budget_depth++
	defer {
		if outer && !vm.is_executing_module() { vm.run_queued_promise_jobs() }
		vm.external_budget_depth--
		if outer {
			vm.instruction_budget = previous_budget
			vm.instruction_budget_active = previous_active
			vm.instruction_budget_error = previous_error
		}
	}
	return call(mut vm, function, this_value, arguments)
}

// Run one embedding-scheduled Promise job with a budget shared by its native
// algorithms and nested author functions. The host owns microtask ordering.
pub fn (mut vm VM) run_promise_job_with_limits(job PromiseJob, limits ExecutionLimits) !Value {
	// Settlement and thenable handling can allocate even when no bytecode
	// runs. Keep those allocations in the same collected scope as author code.
	js_heap_entered := platform.js_heap_enter()
	defer { platform.js_heap_leave(js_heap_entered) }
	outer := vm.run_executable_depth == 0 && vm.external_budget_depth == 0
	previous_budget, previous_active := vm.instruction_budget, vm.instruction_budget_active
	previous_error := vm.instruction_budget_error
	if outer {
		vm.instruction_budget = limits.max_instructions
		vm.instruction_budget_active = limits.max_instructions != 0
		vm.instruction_budget_error = none
	}
	vm.external_budget_depth++
	defer {
		vm.external_budget_depth--
		if outer {
			vm.instruction_budget = previous_budget
			vm.instruction_budget_active = previous_active
			vm.instruction_budget_error = previous_error
		}
	}
	vm.consume_execution_budget()!
	return job()
}
