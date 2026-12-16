module libjs

@[heap]
struct InterpreterTestLog {
mut:
	numbers []int
}

fn run_bytecode(mut vm VM, mut frame ExecutionContext, executable &Executable, limits ExecutionLimits) !Value {
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	return vm.run_executable(mut frame, executable, 0, limits)
}

fn bytecode_frame(mut vm VM, executable &Executable, args []Value) &ExecutionContext {
	mut frame := ExecutionContext.create(executable.registers_and_locals_count,
		executable.constants, u32(args.len))
	frame.realm = vm.realm()
	frame.lexical_environment = Environment(vm.realm().global_environment_record())
	frame.variable_environment = frame.lexical_environment
	for index, value in args {
		frame.values[executable.registers_and_locals_count + u32(executable.constants.len) +
			u32(index)] = value
	}
	return frame
}

fn test_inline_argument_nullish_branch_and_return_keep_exact_budget_and_registers() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	reg := Operand.register(5)
	executable := &Executable{
		registers_and_locals_count: 6
		constants: [Value.from_i32(42)]
		instructions: [
			Instruction{op: .get_argument, dst: reg}
			Instruction{op: .jump_if_nullish, lhs: reg, target: 3}
			Instruction{op: .end, lhs: reg}
			Instruction{op: .end, lhs: Operand.constant(0)}
		]
		bytecode_length: 4
	}
	for arguments in [ []Value{}, [js_undefined()], [js_null()], [Value.from_bool(false)],
		[Value.from_i32(0)], [Value.from_i32(3)]] {
		mut frame := bytecode_frame(mut vm, executable, arguments)
		nullish := arguments.len == 0 || arguments[0].is_nullish()
		expected := if nullish { Value.from_i32(42) } else { arguments[0] }
		if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 2}) {
			assert false, 'return must consume an instruction from the shared budget'
		} else {
			assert is_throw_completion(err)
		}
		assert frame.program_counter == if nullish { u32(3) } else { u32(2) }
		assert same_value(run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 3})!, expected)
		assert same_value(frame.values[register_return_value], expected)
		assert frame.values[register_exception].is_special_empty_value()
		assert frame.program_counter == executable.bytecode_length
		assert vm.running_execution_context() == base
	}
	mut empty := bytecode_frame(mut vm, executable, [js_special_empty_value()])
	if _ := run_bytecode(mut vm, mut empty, executable, ExecutionLimits{}) {
		assert false, 'an uninitialized operand must still fail'
	} else {
		assert is_throw_completion(err)
		assert (thrown_value(err).as_object().error_message() or { '' }) == 'Bytecode read an uninitialized operand'
	}
}

fn test_interpreter_move_pairs_keep_independent_entry_and_budget_boundaries() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	first := Operand.register(5)
	second := Operand.register(6)
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [Value.from_i32(42)]
		instructions: [Instruction{op: .mov, lhs: Operand.constant(0), dst: first},
			Instruction{op: .mov, lhs: first, dst: second}, Instruction{op: .end, lhs: second}]
		bytecode_length: 3
	}
	for budget in [u64(1), 2] {
		mut frame := bytecode_frame(mut vm, executable, [])
		if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: budget}) {
			assert false, 'Each move and the return must consume its own instruction'
		} else {
			assert is_throw_completion(err)
		}
		assert frame.program_counter == u32(budget)
		assert frame.values[5].as_i32() == 42
		assert (frame.values[6].is_int32() && frame.values[6].as_i32() == 42) == (budget == 2)
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 3})!.as_i32() == 42
	activity := vm.diagnose_native_code(false)!
	assert (activity.interpreted_move_pairs > 0) == (interpreted_move_pairs && direct_interpreted_moves && inline_interpreter_dispatch)

	mut resumed := bytecode_frame(mut vm, executable, [])
	resumed.values[5] = Value.from_i32(17)
	vm.push_execution_context_checked(mut resumed)!
	defer { vm.pop_execution_context() }
	assert vm.run_executable(mut resumed, executable, 1, ExecutionLimits{max_instructions: 2})!.as_i32() == 17
}

fn test_interpreter_move_pair_keeps_second_move_exception_position() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	first := Operand.register(5)
	second := Operand.register(6)
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [Value.from_i32(42), js_special_empty_value()]
		instructions: [Instruction{op: .mov, lhs: Operand.constant(0), dst: first},
			Instruction{op: .mov, lhs: Operand.constant(1), dst: second}, Instruction{op: .end, lhs: second},
			Instruction{op: .catch_op, dst: second}, Instruction{op: .end, lhs: second}]
		bytecode_length: 5
		exception_handlers: [ExceptionHandlers{start_offset: 1, end_offset: 2, handler_offset: 3, catches_exception: true}]
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	value := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 4})!
	assert value.as_object().error_message()? == 'Bytecode read an uninitialized operand'
	assert frame.values[5].as_i32() == 42
}

fn test_array_literal_allocation_keeps_budget_and_routes_errors_to_catch() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for length in [Value.from_i32(3), Value.from_f64(4294967296), js_special_empty_value()] {
		reg := Operand.register(5)
		executable := &Executable{
			registers_and_locals_count: 6
			constants: [length]
			instructions: [
				Instruction{op: .new_array, dst: reg, lhs: Operand.constant(0)},
				Instruction{op: .end, lhs: reg},
				Instruction{op: .catch_op, dst: reg},
				Instruction{op: .end, lhs: reg},
			]
			bytecode_length: 4
			exception_handlers: [ExceptionHandlers{
				start_offset: 0
				end_offset: 1
				handler_offset: 2
				catches_exception: true
			}]
		}
		mut frame := bytecode_frame(mut vm, executable, [])
		result := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 3})!.as_object()
		if length.is_int32() {
			assert result.array_object?.length == 3
			if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 1}) {
				assert false, 'Allocation and End each consume an instruction'
			} else {
				assert thrown_value(err).as_object().error_message()?.contains('budget')
			}
		} else if length.is_special_empty_value() {
			assert result.error_message()? == 'Bytecode read an uninitialized operand'
		} else {
			assert result.error_kind()? == .range_error
		}
	}
}

fn test_interpreter_reads_replaced_register_storage_after_callbacks() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	key := PropertyName.from_str('replaceRegisters')
	for throws in [false, true] {
		callback := NativeFunction.create(mut vm, vm.realm(), none, fn [throws] (mut vm VM) !Value {
			stack := vm.execution_context_stack()
			mut caller := unsafe { &ExecutionContext(stack[stack.len - 2]) }
			records := caller.values.clone()
			assert records.data != caller.values.data
			caller.values = records
			caller.values[5] = Value.from_i32(42)
			if throws { return throw_completion(Value.from_i32(17)) }
			return Value.from_i32(1)
		}, 0, key, none)
		mut holder := Object.create(vm.realm(), none)
		holder.define_direct_accessor(key, callback.object, callback.object, attribute_configurable)
		mut global := vm.get_global_object()
		global.define_direct_accessor(key, callback.object, none, attribute_configurable)
		for operation in [
			Instruction{op: .call, lhs: Operand.constant(0), rhs: Operand.constant(1), dst: Operand.register(7)},
			Instruction{op: .get_binding, dst: Operand.register(7)},
			Instruction{op: .get_callee_and_this, dst: Operand.register(7), rhs: Operand.register(8)},
			Instruction{op: .get_property, lhs: Operand.constant(2), rhs: Operand.constant(3), dst: Operand.register(7)},
			Instruction{op: .put_property, lhs: Operand.constant(2), rhs: Operand.constant(3), src: Operand.constant(4)},
			Instruction{op: .typeof_binding, dst: Operand.register(7)},
		] {
			executable := &Executable{
				registers_and_locals_count: 9
				constants: [Value.from_object(callback.object), js_undefined(), Value.from_object(holder),
					Value.from_string(vm.create_string_from_str('replaceRegisters')), Value.from_i32(19)]
				identifier_table: [utf16_string('replaceRegisters')]
				instructions: [
					Instruction{op: .mov, lhs: Operand.constant(4), dst: Operand.register(5)}
					operation
					Instruction{op: .jump, target: 4}
					Instruction{op: .catch_op, dst: Operand.register(8)}
					Instruction{op: .mov, lhs: Operand.register(5), dst: Operand.register(6)}
					Instruction{op: .end, lhs: Operand.register(6)}
				]
				bytecode_length: 6
				exception_handlers: [ExceptionHandlers{start_offset: 1, end_offset: 2, handler_offset: 3, catches_exception: true}]
			}
			mut frame := bytecode_frame(mut vm, executable, [])
			assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 100})!.as_i32() == 42
			assert frame.values[6].as_i32() == 42
			if throws { assert frame.values[8].as_i32() == 17 }
		}
	}
}

fn test_inline_dispatch_publishes_call_sites_and_resumes_at_catch() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut observed := &InterpreterTestLog{}
	function := NativeFunction.create(mut vm, vm.realm(), none, fn [mut observed] (mut vm VM) !Value {
		stack := vm.execution_context_stack()
		pc := stack[stack.len - 2].program_counter
		observed.numbers << int(pc)
		if pc == 2 { return throw_completion(Value.from_i32(17)) }
		return Value.from_i32(42)
	}, 0, PropertyName.from_str('observeCallSite'), none)
	result := Operand.register(5)
	callee := Operand.constant(0)
	receiver := Operand.constant(1)
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [Value.from_object(function.object), js_undefined()]
		instructions: [
			Instruction{op: .jump, target: 2}
			Instruction{op: .nop}
			Instruction{op: .call, dst: result, lhs: callee, rhs: receiver}
			Instruction{op: .end, lhs: result}
			Instruction{op: .catch_op, dst: Operand.register(6)}
			Instruction{op: .call, dst: result, lhs: callee, rhs: receiver}
			Instruction{op: .end, lhs: result}
		]
		bytecode_length: 7
		exception_handlers: [
			ExceptionHandlers{start_offset: 2, end_offset: 3, handler_offset: 4, catches_exception: true}
		]
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{})!.as_i32() == 42
	assert observed.numbers == [2, 5]
	assert frame.values[6].as_i32() == 17
	assert frame.program_counter == executable.bytecode_length
}

fn test_a_slow_instruction_at_the_end_of_bytecode_does_not_complete_the_frame() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	executable := &Executable{
		registers_and_locals_count: 6
		constants: [Value.from_i32(42)]
		instructions: [
			Instruction{op: .typeof_op, dst: Operand.register(5), lhs: Operand.constant(0)},
		]
		bytecode_length: 1
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{}) {
		assert false, 'falling off the end cannot complete a bytecode frame'
	} else {
		assert is_throw_completion(err)
		assert (thrown_value(err).as_object().error_message() or { '' }) == 'Bytecode fell off the end without End'
	}
	assert frame.values[5].as_string().str() == 'number'
	assert frame.program_counter == executable.bytecode_length
}

fn test_inline_moves_branches_and_negation_keep_uninitialized_operand_errors() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	reg := Operand.register(5)
	for op in [OpCode.mov, .jump_if_true, .jump_if_false, .not_op] {
		executable := &Executable{
			registers_and_locals_count: 6
			instructions: [
				Instruction{op: .get_argument, dst: reg}
				Instruction{op: op, dst: reg, lhs: reg, target: 2}
				Instruction{op: .end, lhs: reg}
			]
			bytecode_length: 3
		}
		mut empty := bytecode_frame(mut vm, executable, [js_special_empty_value()])
		if _ := run_bytecode(mut vm, mut empty, executable, ExecutionLimits{}) {
			assert false, 'an uninitialized operand must still fail'
		} else {
			assert is_throw_completion(err)
			assert (thrown_value(err).as_object().error_message() or { '' }) == 'Bytecode read an uninitialized operand'
		}
	}
}

fn test_inline_conditional_branches_distinguish_immediate_and_cell_truthiness() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	reg := Operand.register(5)
	values := [
		[js_undefined(), js_null(), Value.from_bool(false), Value.from_f64(-0.0),
			Value.from_string(vm.empty_string())],
		[Value.from_bool(true), Value.from_i32(-1), Value.from_f64(0.5),
			Value.from_string(vm.create_string(utf16_string('0'))),
			Value.from_object(Object.create(vm.realm(), none))],
	]
	for op in [OpCode.jump_if_true, .jump_if_false] {
		executable := &Executable{
			registers_and_locals_count: 6
			constants: [Value.from_i32(0), Value.from_i32(1)]
			instructions: [
				Instruction{op: .get_argument, dst: reg}
				Instruction{op: op, lhs: reg, target: 3}
				Instruction{op: .end, lhs: Operand.constant(0)}
				Instruction{op: .end, lhs: Operand.constant(1)}
			]
			bytecode_length: 4
		}
		for group, operands in values {
			expected := if (group == 1) == (op == .jump_if_true) { 1 } else { 0 }
			for value in operands {
				mut frame := bytecode_frame(mut vm, executable, [value])
				assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{})!.as_i32() == expected
			}
		}
	}
}

fn test_operand_encoding_and_linked_value_layout() {
	executable := &Executable{
		registers_and_locals_count: 8
		local_index_base:           6
		local_variable_names:       [utf16_string('x'), utf16_string('y')]
		constants:                  [Value.from_i32(7)]
	}
	assert Operand.local(1).raw == 0x20000001
	assert Operand.constant(0).raw == 0x40000000
	assert Operand.argument(2).raw == 0x60000002
	assert Operand.local(1).slot(executable, 3, true)! == 7
	assert Operand.constant(0).slot(executable, 3, false)! == 8
	assert Operand.argument(2).slot(executable, 3, true)! == 11
	for operand in [Operand{}, Operand{ raw: 0x80000000 }, Operand.local(2),
		Operand.register(8), Operand.argument(3)] {
		if _ := operand.slot(executable, 3, false) { assert false
		 }
	}
	if _ := Operand.constant(0).slot(executable, 3, true) { assert false
	 }
}

fn test_instruction_loop_uses_locals_constants_arguments_and_restores_vm_state() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	executable := &Executable{
		registers_and_locals_count: 7
		local_index_base:           5
		local_variable_names:       [utf16_string('sum')]
		constants:                  [Value.from_i32(2)]
		instructions:               [
			Instruction{
				op:  .add
				dst: Operand.local(0)
				lhs: Operand.argument(0)
				rhs: Operand.constant(0)
			},
			Instruction{
				op:  .mul
				dst: Operand.register(6)
				lhs: Operand.local(0)
				rhs: Operand.constant(0)
			},
			Instruction{
				op:  .end
				lhs: Operand.register(6)
			},
		]
		bytecode_length:            3
	}
	mut frame := bytecode_frame(mut vm, executable, [Value.from_i32(19)])
	mut checkpoint := &InterpreterTestLog{}
	vm.enqueue_promise_job(fn [mut checkpoint] () !Value {
		checkpoint.numbers << 1
		return js_undefined()
	}, none)
	assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{})!.as_double() == 42
	assert vm.running_execution_context() == base
	assert vm.run_executable_depth() == 0
	assert vm.execution_generation() == 1
	assert checkpoint.numbers == [1]
}

fn test_executable_entry_requires_top_frame_and_initializes_reserved_registers() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	executable := &Executable{
		registers_and_locals_count: reserved_register_count
		instructions: [Instruction{op: .end, lhs: Operand.register(register_this_value)}]
		bytecode_length: 1
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	frame.this_value = js_null()
	// A temporary running context is distinct from the top of the base stack.
	vm.set_running_execution_context(frame)
	if _ := vm.run_executable(mut frame, executable, 0, ExecutionLimits{}) {
		assert false
	} else {
		assert err.msg() == 'Executable frame must be pushed on the VM context stack'
	}
	vm.set_running_execution_context(base)

	frame.values[register_exception] = Value.from_i32(42)
	frame.values[register_return_value] = Value.from_i32(42)
	assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{})!.is_null()
	assert frame.values[register_exception].is_special_empty_value()

	// A previously supplied this register, even undefined, is kept on reentry.
	frame.values[register_this_value] = js_undefined()
	assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{})!.is_undefined()
	assert vm.running_execution_context() == base
}

fn test_instruction_throw_dispatches_to_catch_and_uncaught_throw_stays_a_value() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	executable := &Executable{
		registers_and_locals_count: 6
		constants:                  [Value.from_i32(42)]
		instructions:               [
			Instruction{
				op:  .throw_op
				lhs: Operand.constant(0)
			},
			Instruction{
				op:  .catch_op
				dst: Operand.register(5)
			},
			Instruction{
				op:  .end
				lhs: Operand.register(5)
			},
		]
		bytecode_length:            3
		exception_handlers:         [
			ExceptionHandlers{
				start_offset:      0
				end_offset:        1
				handler_offset:    1
				catches_exception: true
			},
		]
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	assert run_bytecode(mut vm, mut frame, executable, ExecutionLimits{})!.as_i32() == 42
	assert frame.values[register_exception].is_special_empty_value()
	mut uncaught := &Executable{
		registers_and_locals_count: 5
		constants:                  [Value.from_i32(17)]
		instructions:               [
			Instruction{
				op:  .throw_op
				lhs: Operand.constant(0)
			},
		]
		bytecode_length:            1
	}
	mut uncaught_frame := bytecode_frame(mut vm, uncaught, [])
	if _ := run_bytecode(mut vm, mut uncaught_frame, uncaught, ExecutionLimits{}) {
		assert false
	} else {
		assert thrown_value(err).as_i32() == 17
	}
	assert vm.running_execution_context() == base
	assert vm.run_executable_depth() == 0
}

fn test_invalid_bytecode_is_rejected_before_binding_writes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut executable := &Executable{
		registers_and_locals_count: 5
		constants:                  [Value.from_i32(9)]
		identifier_table:           [utf16_string('unexpected')]
		instructions:               [
			Instruction{
				op:         .set_binding
				lhs:        Operand.constant(0)
				identifier: 0
			},
			Instruction{
				op:     .jump
				target: 2
			},
		]
		bytecode_length:            2
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{}) {
		assert false
	} else {
		assert !is_throw_completion(err) && err.msg().contains('Jump target')
	}
	assert !vm.get_global_object().has_own_property(PropertyName.from_utf16(utf16_string('unexpected')))
	assert vm.run_executable_depth() == 0
	assert vm.execution_generation() == 0
	for bad in [
		Instruction{
			op:  .mov
			dst: Operand.constant(0)
			lhs: Operand.constant(0)
		},
		Instruction{
			op:         .get_binding
			dst:        Operand.register(0)
			identifier: 1
		},
		Instruction{
			op:  .end
			lhs: Operand.register(5)
		},
	] {
		executable.instructions[1] = bad
		executable.validate(0) or { continue }
		assert false
	}
}

fn test_instruction_budget_aborts_a_loop_and_restores_block_environment() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	executable := &Executable{
		registers_and_locals_count: 5
		instructions:               [Instruction{ op: .enter_scope },
			Instruction{ op: .jump, target: 1 }]
		bytecode_length:            2
	}
	mut frame := bytecode_frame(mut vm, executable, [])
	original := frame.lexical_environment or { panic('missing environment') }
	if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{ max_instructions: 10 }) {
		assert false
	} else {
		assert thrown_value(err).as_object().error_kind()? == .internal_error
		assert thrown_value(err).as_object().get(mut vm, PropertyName.from_utf16(utf16_string('message')))!.as_string().str().contains('budget')
	}
	assert same_environment(frame.lexical_environment or { panic('missing environment') }, original)
	assert vm.running_execution_context() == base
	assert vm.run_executable_depth() == 0
}

fn test_strict_equality_branch_preserves_budget_target_operand_and_resume() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	result := Operand.register(5)
	for op in [OpCode.strict_equals, .strict_inequals] {
		for jump in [OpCode.jump_if_true, .jump_if_false] {
			for same_slot in [false, true] {
				executable := &Executable{
					registers_and_locals_count: 6
					constants: [Value.from_i32(7), Value.from_bool(op != .strict_equals)]
					instructions: [
						Instruction{op: op, lhs: Operand.constant(0), rhs: Operand.constant(0), dst: result}
						Instruction{op: jump, lhs: if same_slot { result } else { Operand.constant(1) }, target: 3}
						Instruction{op: .end, lhs: Operand.constant(0)}
						Instruction{op: .end, lhs: result}
					]
					bytecode_length: 4
				}
				condition := op == .strict_equals
				taken := (condition == same_slot) == (jump == .jump_if_true)
				for budget in [u64(1), 2] {
					mut frame := bytecode_frame(mut vm, executable, [])
					if _ := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: budget}) {
						assert false
					} else {
						assert is_throw_completion(err)
					}
					assert frame.values[5].as_bool() == condition
					assert frame.program_counter == if budget == 1 { u32(1) } else if taken { u32(3) } else { u32(2) }
				}
				mut frame := bytecode_frame(mut vm, executable, [])
				value := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 3})!
				assert value.is_boolean() == taken
				if taken { assert value.as_bool() == condition }
				if same_slot {
					mut resumed := bytecode_frame(mut vm, executable, [])
					resumed.values[5] = Value.from_bool(!condition)
					vm.push_execution_context_checked(mut resumed)!
					defer { vm.pop_execution_context() }
					answer := vm.run_executable(mut resumed, executable, 1, ExecutionLimits{max_instructions: 2})!
					assert answer.is_boolean() == !taken
				}
			}
		}
	}
	stats := vm.diagnose_native_code(false)!
	assert stats.interpreted_equality_branches == if inline_interpreter_dispatch && !separate_equality_branch { u64(8) } else { u64(0) }
}

fn test_dispatch_activity_follows_diagnostics_between_frames() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	result := Operand.register(5)
	executable := &Executable{
		registers_and_locals_count: 6
		constants: [Value.from_i32(7)]
		instructions: [
			Instruction{op: .strict_equals, lhs: Operand.constant(0), rhs: Operand.constant(0), dst: result}
			Instruction{op: .end, lhs: result}
		]
		bytecode_length: 2
	}
	for enabled in [true, false, true] {
		vm.diagnose_native_code(enabled)!
		mut frame := bytecode_frame(mut vm, executable, [])
		value := run_bytecode(mut vm, mut frame, executable, ExecutionLimits{max_instructions: 2})!
		assert value.is_boolean() && value.as_bool()
		stats := vm.diagnose_native_code(false)!
		expected := enabled && inline_interpreter_dispatch && inline_tagged_strict_equality
		assert stats.interpreted_tagged_strict_equality_steps == if expected { u64(1) } else { u64(0) }
	}
}
