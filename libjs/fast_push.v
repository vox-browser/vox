module libjs

import os
import platform

const keep_compiler_output_buffers = os.getenv('VOX_LIBJS_KEEP_COMPILER_OUTPUT_BUFFERS') == '1'
const scan_bytecode_records = os.getenv('VOX_LIBJS_SCAN_BYTECODE_RECORDS') == '1'
const reserve_compiler_output_buffers = os.getenv('VOX_LIBJS_RESERVE_COMPILER_OUTPUT_BUFFERS') != '0'
const group_compiler_output_buffers = os.getenv('VOX_LIBJS_GROUP_COMPILER_OUTPUT_BUFFERS') != '0'

const initial_instruction_capacity = 24
const initial_constant_capacity = 8
const initial_source_position_capacity = 12

struct CompilerOutputReservation {
	instructions [initial_instruction_capacity]Instruction
	constants    [initial_constant_capacity]Value
	positions    [initial_source_position_capacity]BytecodeSourcePosition
}

// These records consist entirely of integers. Keep their published buffers
// atomic in the collected heap. Value constants still use scanned storage.
fn new_bytecode_records[T](count int) []T {
	$if T is Instruction || T is Operand || T is OperandSlots || T is BytecodeSourcePosition {
		$if vox_js_heap ? {
			if count > 0 && !scan_bytecode_records {
				size := int(sizeof(T))
				return array{data: unsafe { malloc_noscan(count * size) }, len: count,
					cap: count, element_size: size}
			}
		}
		return []T{len: count}
	} $else {
		$compile_error('Expected a pointer-free LibJS bytecode record')
	}
}

fn copy_bytecode_records[T](source voidptr, count int) []T {
	result := new_bytecode_records[T](count)
	if count > 0 {
		unsafe { vmemcpy(result.data, source, count * int(sizeof(T))) }
	}
	return result
}

fn publish_bytecode_records[T](records []T) []T {
	$if vox_js_heap ? {
		if !scan_bytecode_records {
			return copy_bytecode_records[T](records.data, records.len)
		}
	}
	return records[..records.len].clone()
}

// `array << value` is a helper call that checks capacity and copies the
// element bytes. Per-call stacks push one small element into existing
// capacity almost every time; only growth needs the helper.
@[inline]
fn push_within_capacity[T](mut values []T, value T) {
	if values.len < values.cap {
		unsafe {
			mut data := &T(values.data)
			data[values.len] = value
			values.len++
		}
		return
	}
	values << value
}

// Allocate growth buffers in scratch. Instruction operands and constants
// may refer to allocations made by the caller before the push.
@[inline]
fn push_compiler_output[T](mut values []T, value T, storage platform.ThreadScratchScope) {
	$if prealloc {
		if values.len == values.cap {
			previous := values.data
			bytes := uint(values.cap) * uint(sizeof(T))
			storage.resume()
			values << value
			if previous != values.data {
				unsafe { prealloc_discard_pages(previous, bytes) }
			}
			storage.suspend()
			return
		}
	}
	push_within_capacity(mut values, value)
}

fn (mut generator BytecodeGenerator) begin_compiler_output() bool {
	$if prealloc {
		if !keep_compiler_output_buffers {
			generator.output_storage = platform.begin_thread_scratch('LibJS bytecode output')
			if reserve_compiler_output_buffers {
				// Start the common buffers together while scratch is active.
				// Call operands remain lazy because many bodies never need them.
				generator.reserve_compiler_output()
			}
			generator.output_storage.suspend()
			return reserve_compiler_output_buffers
		}
	}
	return false
}

fn (mut generator BytecodeGenerator) reserve_compiler_output() {
	mut executable := generator.executable
	if !group_compiler_output_buffers {
		executable.instructions = []Instruction{cap: initial_instruction_capacity}
		executable.constants = []Value{cap: initial_constant_capacity}
		executable.bytecode_source_positions = []BytecodeSourcePosition{cap: initial_source_position_capacity}
		return
	}
	// The scratch scope owns the shared storage. Each array can grow into
	// its own allocation while the other two keep their original backing.
	unsafe {
		block := malloc(int(sizeof(CompilerOutputReservation)))
		executable.instructions = compiler_output_section[Instruction](
			block + __offsetof(CompilerOutputReservation, instructions), 0, initial_instruction_capacity)
		executable.constants = compiler_output_section[Value](
			block + __offsetof(CompilerOutputReservation, constants), 0, initial_constant_capacity)
		executable.bytecode_source_positions = compiler_output_section[BytecodeSourcePosition](
			block + __offsetof(CompilerOutputReservation, positions), 0, initial_source_position_capacity)
	}
}

@[inline]
fn compiler_output_section[T](data &u8, len int, cap int) []T {
	return array{
		data: data
		len: len
		cap: cap
		element_size: int(sizeof(T))
		flags: .nofree
	}
}

// These integer records have the same lifetime and may share an atomic
// allocation. Constants still need a separate, scanned buffer.
fn (mut executable Executable) publish_grouped_bytecode_records() {
	instruction_bytes := executable.instructions.len * int(sizeof(Instruction))
	position_bytes := executable.bytecode_source_positions.len * int(sizeof(BytecodeSourcePosition))
	operand_bytes := executable.argument_operands.len * int(sizeof(Operand))
	if instruction_bytes == 0 && position_bytes == 0 && operand_bytes == 0 { return }
	// Instructions and positions occupy multiples of eight bytes. Put the
	// four-byte operands last so each region retains its alignment.
	unsafe {
		block := malloc_noscan(instruction_bytes + position_bytes + operand_bytes)
		executable.instructions = copy_compiler_output_section(executable.instructions, block)
		executable.bytecode_source_positions = copy_compiler_output_section(executable.bytecode_source_positions,
			block + instruction_bytes)
		executable.argument_operands = copy_compiler_output_section(executable.argument_operands,
			block + instruction_bytes + position_bytes)
	}
}

@[inline]
fn copy_compiler_output_section[T](records []T, destination &u8) []T {
	if records.len == 0 { return []T{} }
	unsafe { vmemcpy(destination, records.data, records.len * int(sizeof(T))) }
	return compiler_output_section[T](destination, records.len, records.len)
}

fn (mut generator BytecodeGenerator) publish_compiler_output() {
	$if prealloc {
		if !keep_compiler_output_buffers {
			// The suspended scope leaves the final buffers in the caller's
			// arena. Clone only populated elements before releasing scratch.
			mut executable := generator.executable
			grouped := $if vox_js_heap ? { group_compiler_output_buffers && !scan_bytecode_records } $else { false }
			if grouped {
				executable.publish_grouped_bytecode_records()
				executable.constants = executable.constants[..executable.constants.len].clone()
			} else {
				executable.instructions = publish_bytecode_records(executable.instructions)
				executable.constants = executable.constants[..executable.constants.len].clone()
				executable.argument_operands = publish_bytecode_records(executable.argument_operands)
				executable.bytecode_source_positions = publish_bytecode_records(executable.bytecode_source_positions)
			}
			generator.output_storage.finish()
		}
	}
}

// array.last() followed by delete_last(), with one emptiness check.
@[inline]
fn pop_last[T](mut values []T, empty_message string) T {
	if values.len == 0 { panic(empty_message) }
	unsafe {
		values.len--
		return (&T(values.data))[values.len]
	}
}
