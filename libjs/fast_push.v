module libjs

import os
import platform

const keep_compiler_output_buffers = os.getenv('VOX_LIBJS_KEEP_COMPILER_OUTPUT_BUFFERS') == '1'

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

fn (mut generator BytecodeGenerator) begin_compiler_output() {
	$if prealloc {
		if !keep_compiler_output_buffers {
			generator.output_storage = platform.begin_thread_scratch('LibJS bytecode output')
			generator.output_storage.suspend()
		}
	}
}

fn (mut generator BytecodeGenerator) publish_compiler_output() {
	$if prealloc {
		if !keep_compiler_output_buffers {
			// The suspended scope leaves the final buffers in the caller's
			// arena. Clone only populated elements before releasing scratch.
			mut executable := generator.executable
			executable.instructions = executable.instructions[..executable.instructions.len].clone()
			executable.constants = executable.constants[..executable.constants.len].clone()
			executable.argument_operands = executable.argument_operands[..executable.argument_operands.len].clone()
			executable.bytecode_source_positions =
				executable.bytecode_source_positions[..executable.bytecode_source_positions.len].clone()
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
