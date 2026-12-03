module libjs

import dl
import os

struct SlowSpanTrace {
mut:
	positions []u32
	jump_at_two bool = true
}

fn trace_native_slow_span(opaque voidptr, pc u32) u32 {
	mut trace := unsafe { &SlowSpanTrace(opaque) }
	trace.positions << pc
	return if trace.jump_at_two && pc == 2 { u32(5) } else { pc + 1 }
}

fn test_native_helper_span_keeps_branch_targets_resume_pcs_and_early_exits() {
	directory := os.join_path(os.temp_dir(), 'vox-native-span-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 6
		constants: [Value.from_i32(42)]
		instructions: [
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .jump, target: 1},
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .end, lhs: Operand.constant(0)},
		]
		bytecode_length: 7
	}
	for fast_compile in [false, true] {
		source, fast_count := native_source([executable], fast_compile)!
		assert fast_count == 2
		if fast_compile {
			assert source.contains('helper_pc[]="1110110"')
			assert source.contains('case 0:\ncase 1:\ncase 2:\ncase 4:\ncase 5:\ngoto fallback;')
			assert source.contains('L1: next=1; goto fallback;')
			assert !source.contains('R1:')
		} else {
			assert source.contains('case 1:\ncase 2:\ngoto R1;')
			assert source.contains('case 4:\ncase 5:\ngoto R4;')
		}
		assert !source.contains('L2:')
		assert !source.contains('L5:')
		build := prepare_native_library([executable], directory, '/usr/bin/clang', fast_compile)!
		compiled := build.load(build.compile()!)!
		defer { dl.close(compiled.handle) }
		mut frame := ExecutionContext.create(6, executable.constants, 0)
		entry := compiled.entries[0]
		mut budget := u64(2)
		mut steps := u64(0)
		mut pc := u32(3)
		mut trace := &SlowSpanTrace{}
		assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 5
		assert trace.positions == [u32(1), 2]
		assert steps == 1 && budget == 1
		pc = 5
		assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 0xffffffff
		assert trace.positions == [u32(1), 2, 5]
		assert pc == 0xfffffffe && steps == 2 && budget == 0
		assert frame.values[register_return_value].as_double() == 42
	}
}

fn test_bulk_helper_loop_exits_at_final_bytecode_boundary() {
	directory := os.join_path(os.temp_dir(), 'vox-native-helper-boundary-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 6
		instructions: [
			Instruction{op: .nop},
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .new_object, dst: Operand.register(5)},
		]
		bytecode_length: 3
	}
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	mut frame := ExecutionContext.create(6, [], 0)
	mut trace := &SlowSpanTrace{jump_at_two: false}
	mut budget := u64(1)
	mut steps := u64(0)
	mut pc := u32(1)
	entry := compiled.entries[0]
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 0xffffffff
	assert trace.positions == [u32(1), 2]
	assert pc == 3 && steps == 0 && budget == 1
}

struct CombinedHelperTrace {
	invocation NativeInvocation
mut:
	positions []u32
	leave_at_second_read bool = true
}

fn trace_combined_slow_step(state voidptr, pc u32) u32 {
	mut trace := unsafe { &CombinedHelperTrace(state) }
	trace.positions << pc
	return pc + 1
}

fn trace_combined_property_step(state voidptr, plan voidptr) u32 {
	mut trace := unsafe { &CombinedHelperTrace(state) }
	pc := unsafe { *(&u32(plan)) }
	trace.positions << (pc + 100)
	return if pc == 4 && trace.leave_at_second_read { u32(1) } else { pc + 1 }
}

fn test_bulk_property_and_vm_steps_share_a_resumable_run() {
	directory := os.join_path(os.temp_dir(), 'vox-native-combined-helpers-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	property := Instruction{
		op: .get_property
		lhs: Operand.register(5)
		rhs: Operand.constant(0)
		dst: Operand.register(6)
	}
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [js_undefined(), Value.from_i32(42)]
		instructions: [
			Instruction{op: .jump, target: 2},
			Instruction{op: .new_object, dst: Operand.register(5)},
			property,
			Instruction{op: .new_object, dst: Operand.register(5)},
			property,
			Instruction{op: .end, lhs: Operand.constant(1)},
		]
		bytecode_length: 6
	}
	source, _ := native_source([executable], true)!
	if use_native_combined_helpers {
		assert source.contains('case 0: goto L0;')
		assert source.contains('L2: next=2; goto fallback;')
		assert !source.contains('case 4: goto L4;')
	}
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	entry := compiled.entries[0]
	mut frame := ExecutionContext.create(7, executable.constants, 0)
	mut trace := &CombinedHelperTrace{
		invocation: NativeInvocation{
			vm: unsafe { nil }
			executable: executable
			property_read_step: voidptr(trace_combined_property_step)
		}
	}
	assert voidptr(trace) == voidptr(&trace.invocation)
	mut pc := u32(0)
	mut budget := u64(2)
	mut steps := u64(0)
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_combined_slow_step, &steps, 0) == 1
	assert trace.positions == [u32(102), 3, 104]
	assert budget == 1 && steps == 1
	trace.leave_at_second_read = false
	pc = 4
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_combined_slow_step, &steps, 0) == 0xffffffff
	assert trace.positions == [u32(102), 3, 104, 104]
	assert pc == 0xfffffffe && budget == 0 && steps == 2
	assert frame.values[register_return_value].as_i32() == 42
}

fn test_bulk_native_fallback_resumes_after_guard_failure_and_returns_nonsequential_pc() {
	directory := os.join_path(os.temp_dir(), 'vox-native-bulk-fallback-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [Value.from_i32(42)]
		instructions: [
			Instruction{op: .mov, lhs: Operand.register(6), dst: Operand.register(5)},
			Instruction{op: .mov, lhs: Operand.constant(0), dst: Operand.register(5)},
			Instruction{op: .end, lhs: Operand.register(5)},
		]
		bytecode_length: 3
	}
	source, _ := native_source([executable], true)!
	assert source.contains('L0: next=0; goto moves;')
	assert source.contains('case 0:\ncase 1:\ngoto moves;')
	assert source.contains('S2: next=2; goto fallback;')
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compile_ms := build.compile()!
	compiled := build.load(compile_ms)!
	defer { dl.close(compiled.handle) }
	mut frame := ExecutionContext.create(7, executable.constants, 0)
	frame.values[6] = js_special_empty_value()
	entry := compiled.entries[0]
	mut budget := u64(2)
	mut steps := u64(0)
	mut pc := u32(0)
	mut trace := &SlowSpanTrace{}
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 0xffffffff
	assert trace.positions == [u32(0)]
	assert pc == 0xfffffffe && steps == 2 && budget == 0
	assert frame.values[register_return_value].as_double() == 42
	pc = 2
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 5
	assert trace.positions == [u32(0), 2]
	assert pc == 2 && steps == 2 && budget == 0
}

fn test_bulk_move_runs_preserve_branch_targets_resume_positions_and_budget() {
	directory := os.join_path(os.temp_dir(), 'vox-native-bulk-moves-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [Value.from_i32(42)]
		instructions: [
			Instruction{op: .jump, target: 2},
			Instruction{op: .mov, lhs: Operand.constant(0), dst: Operand.register(5)},
			Instruction{op: .mov, lhs: Operand.register(5), dst: Operand.register(6)},
			Instruction{op: .mov, lhs: Operand.register(6), dst: Operand.register(5)},
			Instruction{op: .end, lhs: Operand.register(5)},
		]
		bytecode_length: 5
	}
	executable.validate(0)!
	source, fast_count := native_source([executable], true)!
	assert fast_count == 5
	assert source.contains('L2: next=2; goto moves;')
	assert !source.contains('L3:')
	assert source.contains('case 1:\ncase 2:\ncase 3:\ngoto moves;')
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	entry := compiled.entries[0]
	mut frame := ExecutionContext.create(7, executable.constants, 0)
	mut trace := &SlowSpanTrace{}
	mut pc := u32(0)
	mut budget := u64(4)
	mut steps := u64(0)
	frame.values[5] = Value.from_i32(17)
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 0xffffffff
	assert pc == 0xfffffffe && steps == 4 && budget == 0
	assert frame.values[register_return_value].as_i32() == 17
	assert frame.values[6].as_i32() == 17
	assert trace.positions.len == 0

	pc = 1
	budget = 1
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 5
	assert trace.positions == [u32(2)]
	assert steps == 5 && budget == 0
	assert frame.values[5].as_i32() == 42
	assert frame.values[6].as_i32() == 17

	pc = 3
	budget = 2
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 0) == 0xffffffff
	assert pc == 0xfffffffe && steps == 7 && budget == 0
	assert frame.values[register_return_value].as_i32() == 17
	assert trace.positions == [u32(2)]
}

fn test_bulk_move_table_skips_wide_slots_and_sparse_bodies() {
	wide := &Executable{
		registers_and_locals_count: 65537
		instructions: [
			Instruction{op: .mov, lhs: Operand.register(5), dst: Operand.register(65535)},
			Instruction{op: .mov, lhs: Operand.register(65536), dst: Operand.register(6)},
		]
		bytecode_length: 2
	}
	assert native_bulk_move_table(wide)!.words.len == 0
	source, _ := native_source([wide], true)!
	assert source.contains('move_value(v,65535,5,')
	assert source.contains('move_value(v,6,65536,')

	move := Instruction{op: .mov, lhs: Operand.register(5), dst: Operand.register(6)}
	mut instructions := []Instruction{len: 20, init: Instruction{op: .nop}}
	instructions[0] = move
	instructions[19] = move
	sparse := &Executable{registers_and_locals_count: 7, instructions: instructions, bytecode_length: 20}
	assert native_bulk_move_table(sparse)!.words.len == 0
}

fn test_bulk_planned_steps_keep_branch_and_resume_pcs_and_guard_accounting() {
	directory := os.join_path(os.temp_dir(), 'vox-native-planned-steps-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	mut instructions := [
		Instruction{op: .jump, target: 2},
		Instruction{op: .get_argument, dst: Operand.register(5)},
	]
	for index in 0 .. 7 {
		instructions << Instruction{op: .add, lhs: Operand.register(if index == 0 { u32(5) } else { u32(6) }),
			rhs: Operand.constant(0), dst: Operand.register(6)}
	}
	instructions << Instruction{op: .end, lhs: Operand.register(6)}
	executable := &Executable{
		registers_and_locals_count: 7
		constants: [Value.from_i32(1)]
		instructions: instructions
		bytecode_length: 10
	}
	executable.validate(0)!
	source, count := native_source([executable], true)!
	assert count == 10
	assert source.contains('L2: next=2; goto planned;')
	assert source.contains('case 1:\ncase 2:\ncase 3:\n')
	assert source.contains('case 8:\ngoto planned;')
	assert !source.contains('L3:')
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	mut frame := ExecutionContext.create(7, executable.constants, 1)
	frame.set_argument(0, Value.from_i32(10))
	frame.values[5] = Value.from_i32(35)
	mut trace := &SlowSpanTrace{}
	mut pc := u32(0)
	mut budget := u64(9)
	mut steps := u64(0)
	entry := compiled.entries[0]
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 1) == 0xffffffff
	assert frame.values[register_return_value].as_i32() == 42
	assert pc == 0xfffffffe && budget == 0 && steps == 9
	assert trace.positions.len == 0

	pc = 1
	budget = 9
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 1) == 0xffffffff
	assert frame.values[register_return_value].as_i32() == 17
	assert pc == 0xfffffffe && budget == 0 && steps == 18
	assert trace.positions.len == 0

	pc = 1
	budget = 1
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span, &steps, 1) == 5
	assert trace.positions == [u32(2)]
	assert budget == 0 && steps == 19
}

fn stop_at_planned_branch_failure(opaque voidptr, pc u32) u32 {
	mut trace := unsafe { &SlowSpanTrace(opaque) }
	trace.positions << pc
	return 0xffffffff
}

fn test_bulk_planned_conditional_jumps_account_for_taken_steps() {
	directory := os.join_path(os.temp_dir(), 'vox-native-planned-branches-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 7
		instructions: [
			Instruction{op: .get_argument, dst: Operand.register(5)},
			Instruction{op: .jump_if_true, lhs: Operand.register(5), target: 3},
			Instruction{op: .not_op, lhs: Operand.register(5), dst: Operand.register(5)},
			Instruction{op: .not_op, lhs: Operand.register(5), dst: Operand.register(6)},
			Instruction{op: .jump_if_false, lhs: Operand.register(6), target: 8},
			Instruction{op: .not_op, lhs: Operand.register(6), dst: Operand.register(6)},
			Instruction{op: .jump_if_true, lhs: Operand.register(5), target: 3},
			Instruction{op: .not_op, lhs: Operand.register(6), dst: Operand.register(6)},
			Instruction{op: .jump_if_true, lhs: Operand.register(5), target: 10},
			Instruction{op: .nop},
			Instruction{op: .end, lhs: Operand.register(6)},
		]
		bytecode_length: 11
	}
	executable.validate(1)!
	source, count := native_source([executable], true)!
	assert count == 11
	if !keep_inline_bulk_branches {
		plans := native_bulk_step_table(executable, true)!
		assert plans.first == 0
		assert plans.rows[1] == [native_bulk_jump_true_step, u32(5), u32(3), u32(0), u32(0), u32(0)]!
		assert plans.rows[4] == [native_bulk_jump_false_step, u32(6), u32(8), u32(0), u32(0), u32(0)]!
		assert plans.rows[3] == [native_bulk_not_step, u32(5), u32(6), u32(0), u32(0), u32(0)]!
		assert source.contains('L3: next=3; goto planned;')
		assert !source.contains('L2:;')
	}
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	entry := compiled.entries[0]
	mut frame := ExecutionContext.create(7, [], 1)
	mut trace := &SlowSpanTrace{}
	for argument in [true, false] {
		frame.set_argument(0, Value.from_bool(argument))
		mut pc := u32(0)
		mut budget := if argument { u64(6) } else { u64(7) }
		expected_steps := budget
		mut steps := u64(0)
		assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc,
			stop_at_planned_branch_failure, &steps, 1) == 0xffffffff
		returned := frame.values[register_return_value]
		assert returned.is_boolean() && !returned.as_bool()
		assert pc == 0xfffffffe && budget == 0 && steps == expected_steps
	}
	assert trace.positions.len == 0

	// Resume inside the plan and take a backward branch before exhausting
	// the budget. The callback must receive the first uncharged position.
	mut pc := u32(6)
	mut budget := u64(2)
	mut steps := u64(0)
	frame.values[5] = Value.from_bool(true)
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc,
		stop_at_planned_branch_failure, &steps, 1) == 0xffffffff
	assert trace.positions == [u32(4)]
	assert budget == 0 && steps == 2

	pc = 1
	budget = 1
	frame.values[5] = js_special_empty_value()
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc,
		stop_at_planned_branch_failure, &steps, 1) == 0xffffffff
	assert trace.positions == [u32(4), 1]
	assert budget == 1 && steps == 2
}

fn test_bulk_native_steps_count_once_and_share_the_isolated_slow_fallback() {
	directory := os.join_path(os.temp_dir(), 'vox-native-bulk-steps-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 7
		instructions: [
			Instruction{op: .get_argument, dst: Operand.register(5)},
			Instruction{op: .mov, lhs: Operand.register(5), dst: Operand.register(6)},
			Instruction{op: .nop},
			Instruction{op: .new_object, dst: Operand.register(5)},
			Instruction{op: .jump, target: 5},
			Instruction{op: .end, lhs: Operand.register(6)},
		]
		bytecode_length: 6
	}
	executable.validate(0)!
	source, fast_count := native_source([executable], true)!
	assert fast_count == 5
	assert source.contains('if(!read_arg(v,5,7u,argc,0u,budget,limited,fast_steps)) goto S0;')
	assert source.contains('if(!move_value(v,6,5,budget,limited,fast_steps)) goto S1;')
	assert source.contains('L3: next=3; goto fallback;')

	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	entry := compiled.entries[0]
	for argc in [u32(0), 1] {
		mut frame := ExecutionContext.create(7, [], argc)
		if argc != 0 { frame.set_argument(0, Value.from_i32(42)) }
		mut trace := &SlowSpanTrace{}
		mut budget := u64(5)
		mut steps := u64(0)
		mut pc := u32(0)
		assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span,
			&steps, argc) == 0xffffffff
		assert trace.positions == [u32(3)]
		assert pc == 0xfffffffe && steps == 5 && budget == 0
		value := frame.values[register_return_value]
		if argc == 0 { assert value.is_undefined() } else { assert value.as_double() == 42 }

		pc = 2
		assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span,
			&steps, argc) == 5
		assert trace.positions == [u32(3), 2]
		assert pc == 2 && steps == 5 && budget == 0
	}
}

fn test_bulk_native_return_counts_once_and_keeps_failed_guards_for_the_vm() {
	directory := os.join_path(os.temp_dir(), 'vox-native-bulk-return-${os.getpid()}')
	os.mkdir(directory)!
	defer { os.rmdir_all(directory) or {} }
	executable := &Executable{
		registers_and_locals_count: 6
		instructions: [Instruction{op: .end, lhs: Operand.register(5)}]
		bytecode_length: 1
	}
	source, fast_count := native_source([executable], true)!
	assert fast_count == 1
	assert source.contains('if(!finish_value(v,5,budget,limited,fast_steps)) goto S0;')
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	entry := compiled.entries[0]
	mut frame := ExecutionContext.create(6, [], 0)
	mut trace := &SlowSpanTrace{}
	mut budget := u64(1)
	mut steps := u64(0)
	mut pc := u32(0)
	frame.values[5] = js_undefined()
	frame.values[register_exception] = Value.from_i32(9)
	assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span,
		&steps, 0) == 0xffffffff
	assert pc == 0xfffffffe && budget == 0 && steps == 1 && trace.positions.len == 0
	assert frame.values[register_return_value].is_undefined()
	assert frame.values[register_exception].is_special_empty_value()

	for empty in [false, true] {
		frame.values[5] = if empty { js_special_empty_value() } else { Value.from_i32(42) }
		frame.values[register_return_value] = Value.from_i32(7)
		frame.values[register_exception] = Value.from_i32(9)
		pc = 0
		budget = if empty { u64(1) } else { u64(0) }
		assert entry(voidptr(trace), frame.values.data, &budget, 1, &pc, trace_native_slow_span,
			&steps, 0) == 0xffffffff
		assert budget == u64(empty) && steps == 1
		assert frame.values[register_return_value].as_double() == 7
		assert frame.values[register_exception].as_double() == 9
	}
	assert trace.positions == [u32(0), 0]
}
