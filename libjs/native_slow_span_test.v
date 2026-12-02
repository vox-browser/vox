module libjs

import dl
import os

struct SlowSpanTrace {
mut:
	positions []u32
}

fn trace_native_slow_span(opaque voidptr, pc u32) u32 {
	mut trace := unsafe { &SlowSpanTrace(opaque) }
	trace.positions << pc
	return if pc == 2 { u32(5) } else { pc + 1 }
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
	source, fast_count := native_source([executable], false)!
	assert fast_count == 2
	assert source.contains('case 1:\ncase 2:\ngoto R1;')
	assert source.contains('case 4:\ncase 5:\ngoto R4;')
	assert !source.contains('L2:')
	assert !source.contains('L5:')
	compiled := native_compile_library([executable], directory, '/usr/bin/clang')!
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
	assert source.contains('S0: next=0; goto fallback;')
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
