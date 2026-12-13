module libjs

fn test_compact_operand_rows_preserve_invalid_tags_and_call_spans() {
	bases := [u32(0), 5, 12, 18]!
	executable := &Executable{
		argument_operands: [Operand.local(5), Operand.register(11), Operand.constant(0)]
		instructions: [
			Instruction{op: .mov, dst: Operand.register(0xffff), lhs: Operand.local(7),
				rhs: Operand.constant(2), src: Operand.argument(0xffff)},
			Instruction{op: .mov, dst: Operand{raw: 0x80000123}, lhs: Operand{raw: 0xa0004321},
				rhs: Operand{raw: 0xc0020abc}, src: Operand{raw: 0xe00d003f}},
			Instruction{op: .call, dst: Operand.local(2), lhs: Operand.register(4),
				rhs: Operand.constant(0), arguments: InstructionArguments{0, 3}},
			Instruction{op: .call, dst: Operand.local(2), lhs: Operand.register(4),
				rhs: Operand.constant(0), arguments: InstructionArguments{2, 2}},
			Instruction{op: .mov, dst: Operand.register(4), lhs: Operand.local(7),
				src: Operand.register(0)},
		]
	}
	slots := executable.compute_operand_slots(bases)
	assert slots[2].src == 11
	assert slots[3].src == 0
	for index, instruction in executable.instructions {
		expected := instruction_operand_slots(&instruction, bases, executable.argument_operands)
		assert slots[index].dst == expected.dst
		assert slots[index].lhs == expected.lhs
		assert slots[index].rhs == expected.rhs
		expected_src := if instruction.op == .mov && interpreted_move_pairs && direct_interpreted_moves {
			if index == 0 { compact_move_pair_tag } else { u16(0xffff) }
		} else {
			expected.src
		}
		assert slots[index].src == expected_src
	}
}

fn test_compact_operand_slot_checks_the_tag_before_reading_a_base() {
	bases := [u32(0), 12, 40, 60]!
	assert compact_operand_slot(Operand.register(7), &bases[0]) == 7
	assert compact_operand_slot(Operand.local(7), &bases[0]) == 19
	assert compact_operand_slot(Operand.constant(7), &bases[0]) == 47
	assert compact_operand_slot(Operand.argument(7), &bases[0]) == 67
	assert compact_operand_slot(Operand.argument(0xffff), &bases[0]) == 59
	for tag in u32(4) .. u32(8) {
		assert compact_operand_slot(Operand{raw: tag << 29}, &bases[0]) == 0xffff
		assert compact_operand_slot(Operand{raw: (tag << 29) | 0x1fffffff}, &bases[0]) == 0xffff
	}
}

fn operand_slots_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'operand-slots.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 500000 })
}

// Inline handlers read registers, locals, constants and arguments through
// slots resolved once per body, with and without the compiler's ownership.
fn test_operand_slots_address_every_operand_kind() {
	for immutable in [false, true] {
		mut vm := VM.create()
		vm.use_immutable_compiler_executables(immutable)!
		create_simple_execution_context(mut vm)
		source := 'function f(a,b){var o={k:a},s=0;for(var i=0;i<b;i++){s=s+o.k*2-i;o.k=o.k+1}return s+(a|0)+(b>>>1)}' +
			'function g(x){return f(x,4)+f(x+1,3)}[g(1),g(2),f(0,0)].join()'
		value := operand_slots_eval(mut vm, source)!
		assert value.as_string().str() == '35,51,0', '${immutable}'
		global := vm.realm().global_object or { panic('Missing global') }
		f := global.internal_get(mut vm, PropertyName.from_str('f'), Value.from_object(global))!
		callable := f.as_object().callable() or { panic('Missing function') }
		if callable is ECMAScriptFunction {
			executable := callable.executable
			assert executable != unsafe { nil }
			assert executable.operand_slots.len == executable.instructions.len
			bases := executable.operand_bases()
			for index, instruction in executable.instructions {
				slots := executable.operand_slots[index]
				assert slots.dst == u16(operand_slot(instruction.dst, bases))
				assert slots.lhs == u16(operand_slot(instruction.lhs, bases))
				assert slots.rhs == u16(operand_slot(instruction.rhs, bases))
				if instruction.op != .call && instruction.op != .mov {
					assert slots.src == u16(operand_slot(instruction.src, bases))
				}
			}
		} else {
			assert false
		}
	}
}

fn test_compact_call_arguments_record_only_contiguous_slots() {
	bases := [u32(0), 5, 12, 18]!
	operands := [Operand.local(5), Operand.register(11), Operand.constant(0), Operand.local(0), Operand.argument(0)]
	assert compact_call_argument_span(InstructionArguments{0, 3}, bases, operands) == 11
	assert compact_call_argument_span(InstructionArguments{0, 4}, bases, operands) == 0
	assert compact_call_argument_span(InstructionArguments{4, 1}, bases, operands) == 0
	assert compact_call_argument_span(InstructionArguments{4, 2}, bases, operands) == 0
	assert compact_call_argument_span(InstructionArguments{0, 0}, bases, operands) == 0
	assert compact_call_argument_span(InstructionArguments{1, 1}, bases, operands) == 12
	consecutive := [Operand.local(0), Operand.local(1), Operand.local(2)]
	assert compact_call_argument_span(InstructionArguments{0, 3}, bases, consecutive) == 6
	malformed := [Operand.local(0), Operand{raw: 0x80000006}]
	assert compact_call_argument_span(InstructionArguments{0, 2}, bases, malformed) == 0
	// Even consecutive raw words can cross a tag boundary. The wrapped
	// base models malformed layout data without requiring a large frame.
	boundary := [Operand.local(0x1fffffff), Operand.constant(0)]
	boundary_bases := [u32(0), 0xe0000002, 4, 16]!
	assert compact_call_argument_span(InstructionArguments{0, 2}, boundary_bases, boundary) == 0
	boundary_body := &Executable{
		instructions: [Instruction{op: .call, arguments: InstructionArguments{0, 2}}]
		argument_operands: boundary
	}
	assert boundary_body.compute_operand_slots(boundary_bases)[0].src == 0
}

fn test_compact_call_spans_follow_the_compiler_ownership_contract() {
	for immutable in [false, true] {
		mut vm := VM.create()
		vm.use_immutable_compiler_executables(immutable)!
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		defer { vm.close_native_code() or {} }
		vm.diagnose_native_code(true)!
		assert operand_slots_eval(mut vm, 'function n(x){return x+1}function f(x){return n(x)}f(40)+f(0)')!.as_i32() == 42
		activity := vm.diagnose_native_code(false)!
		if immutable && interpreted_call_argument_spans && inline_interpreter_dispatch {
			assert activity.interpreted_call_argument_plans == 4
		} else {
			assert activity.interpreted_call_argument_plans == 0
		}
	}
}

fn test_call_with_changed_arguments_reads_the_current_operands() {
	mut vm := VM.create()
	vm.use_immutable_compiler_executables(true)!
	create_simple_execution_context(mut vm)
	assert operand_slots_eval(mut vm, 'function g(x){return x}function f(){return g(1)+3}f()')!.as_i32() == 4
	function := vm.global_object().get(mut vm, PropertyName.from_str('f'))!
	callable := function.as_function()
	assert callable is ECMAScriptFunction
	mut executable := callable.executable
	constant := executable.constants.index(Value.from_i32(3))
	assert constant >= 0
	vm.use_immutable_compiler_executables(false)!
	for instruction in executable.instructions {
		if instruction.op == .call {
			executable.argument_operands[instruction.arguments.offset] = Operand.constant(u32(constant))
			break
		}
	}
	assert call(mut vm, function, js_undefined(), [])!.as_i32() == 6
}

fn test_compact_operand_slots_keep_the_full_u16_range_and_use_wide_execution_after_it() {
	assert sizeof(OperandSlots) == 8
	mut vm := VM.create()
	vm.use_immutable_compiler_executables(true)!
	create_simple_execution_context(mut vm)
	mut stack := vm.interpreter_stack()
	for slot in [u32(compact_operand_slot_count - 1), u32(compact_operand_slot_count)] {
		executable := &Executable{
			registers_and_locals_count: slot
			constants: [Value.from_i32(42)]
			instructions: [
				Instruction{op: .mov, dst: Operand.register(5), lhs: Operand.constant(0)},
				Instruction{op: .end, lhs: Operand.register(5)},
			]
			bytecode_length: 2
		}
		executable.validate(0)!
		vm.remember_compiler_validation(executable)
		assert executable.operand_slots.len == 0
		mark := stack.top()
		mut frame := stack.allocate(executable.registers_and_locals_count, executable.constants, 0) or {
			panic('Missing executable frame')
		}
		vm.push_execution_context_checked(mut frame)!
		result := vm.run_executable(mut frame, executable, 0, ExecutionLimits{})!
		vm.pop_current_context()
		stack.deallocate(mark)
		assert result.as_double() == 42
		if u64(slot) < compact_operand_slot_count {
			assert executable.operand_slots[0].lhs == slot
		} else {
			assert executable.operand_slots.len == 0
		}
	}
}

// A changed layout (here, an extra constant moving the argument base)
// rebuilds the table instead of reusing stale slots.
fn test_operand_slots_follow_layout_changes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert operand_slots_eval(mut vm, 'function h(a,b){return a-b}h(9,4)')!.as_double() == 5
	global := vm.realm().global_object or { panic('Missing global') }
	h := global.internal_get(mut vm, PropertyName.from_str('h'), Value.from_object(global))!
	callable := h.as_object().callable() or { panic('Missing function') }
	if callable is ECMAScriptFunction {
		mut executable := callable.executable
		assert executable != unsafe { nil }
		before := executable.operand_bases()
		executable.constants << Value.from_i32(0)
		after := executable.operand_bases()
		assert after[3] == before[3] + 1
		slots := executable.operand_slots_for(after)
		assert executable.operand_slot_bases[3] == after[3]
		assert voidptr(slots) == voidptr(executable.operand_slots.data)
	} else {
		assert false
	}
	assert operand_slots_eval(mut vm, 'h(10,3)')!.as_double() == 7
}
