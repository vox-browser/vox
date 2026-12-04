module libjs

import os
import platform

const keep_compiler_output_buffers = os.getenv('VOX_LIBJS_KEEP_COMPILER_OUTPUT_BUFFERS') == '1'
const scan_bytecode_records = os.getenv('VOX_LIBJS_SCAN_BYTECODE_RECORDS') == '1'
const reserve_compiler_output_buffers = os.getenv('VOX_LIBJS_RESERVE_COMPILER_OUTPUT_BUFFERS') != '0'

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
				prealloc_discard_pages(previous, bytes)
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
				generator.executable.instructions = []Instruction{cap: 24}
				generator.executable.constants = []Value{cap: 8}
				generator.executable.bytecode_source_positions = []BytecodeSourcePosition{cap: 12}
			}
			generator.output_storage.suspend()
			return reserve_compiler_output_buffers
		}
	}
	return false
}

fn (mut generator BytecodeGenerator) publish_compiler_output() {
	$if prealloc {
		if !keep_compiler_output_buffers {
			// The suspended scope leaves the final buffers in the caller's
			// arena. Clone only populated elements before releasing scratch.
			mut executable := generator.executable
			executable.instructions = publish_bytecode_records(executable.instructions)
			executable.constants = executable.constants[..executable.constants.len].clone()
			executable.argument_operands = publish_bytecode_records(executable.argument_operands)
			executable.bytecode_source_positions = publish_bytecode_records(executable.bytecode_source_positions)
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
