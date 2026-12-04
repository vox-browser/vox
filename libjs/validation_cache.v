module libjs

import os

const match_live_validation_shape = os.getenv('VOX_LIBJS_MATCH_LIVE_VALIDATION_SHAPE') != '0'

// Executable remains mutable. Reuse validation only when every byte that the
// validator inspects is unchanged, including nested call operands and handlers.
// This is an exact comparison, not a hash or an immutability assumption.
const validation_snapshot_limit = 64 * 1024

struct ValidationShape {
	arguments       u32
	registers       u32
	local_base      u32
	bytecode_length u32
	instructions    int
	constants       int
	locals          int
	identifiers     int
	functions       int
	class_fields    int
	classes         int
	handlers        int
}

@[heap]
struct ValidationSnapshot {
	shape        ValidationShape
	minimum_arguments u32
	validated_arguments u32
	instructions []u8
	handlers     []u8
	operands     []u8
}

pub struct ValidationActivity {
pub:
	hits   u64
	misses u64
}

$if test {
	__global validation_cache_disabled_for_test bool
	__global validation_cache_diagnostic_for_test bool
	__global validation_cache_hits_for_test u64
	__global validation_cache_misses_for_test u64
	pub fn set_validation_cache_for_testing(enabled bool) {
		validation_cache_disabled_for_test = !enabled
	}
	pub fn diagnose_validation_cache_for_testing(enabled bool) ValidationActivity {
		previous := ValidationActivity{validation_cache_hits_for_test, validation_cache_misses_for_test}
		validation_cache_hits_for_test = 0
		validation_cache_misses_for_test = 0
		validation_cache_diagnostic_for_test = enabled
		return previous
	}
}

fn (executable &Executable) validation_shape(arguments u32) ValidationShape {
	return ValidationShape{validation_shape_arity(arguments), executable.registers_and_locals_count, executable.local_index_base, executable.bytecode_length, executable.instructions.len, executable.constants.len, executable.local_variable_names.len, executable.identifier_table.len, executable.validation_function_count(), executable.class_field_initializers.len, executable.class_source_spans.len, executable.exception_handlers.len}
}

@[inline]
fn validation_shape_arity(arguments u32) u32 {
	return if use_validation_arity() { u32(0) } else { arguments }
}

@[inline]
fn (executable &Executable) validation_function_count() int {
	return if executable.parsed_source == unsafe { nil } { -1 } else { executable.parsed_source.function_table.entries.len }
}

// Compare a saved shape to live fields without filling a second record on
// each bytecode entry. Keep the same shape for compiler and mutable caches.
@[inline]
fn (shape &ValidationShape) matches(executable &Executable, arguments u32) bool {
	if !match_live_validation_shape { return *shape == executable.validation_shape(arguments) }
	return shape.arguments == validation_shape_arity(arguments)
		&& shape.registers == executable.registers_and_locals_count
		&& shape.local_base == executable.local_index_base
		&& shape.bytecode_length == executable.bytecode_length
		&& shape.instructions == executable.instructions.len
		&& shape.constants == executable.constants.len
		&& shape.locals == executable.local_variable_names.len
		&& shape.identifiers == executable.identifier_table.len
		&& shape.functions == executable.validation_function_count()
		&& shape.class_fields == executable.class_field_initializers.len
		&& shape.classes == executable.class_source_spans.len
		&& shape.handlers == executable.exception_handlers.len
}

fn validation_bytes_equal(bytes []u8, data voidptr, count int) bool {
	return bytes.len == count && (count == 0 || unsafe { vmemcmp(bytes.data, data, count) } == 0)
}

fn validation_copy_bytes(data voidptr, count int) []u8 {
	mut bytes := []u8{len: count}
	if count > 0 { unsafe { vmemcpy(bytes.data, data, count) } }
	return bytes
}

fn (executable &Executable) reuse_validation(arguments u32) bool {
	$if test {
		if validation_cache_disabled_for_test { return false }
	}
	if snapshot := executable.validation_snapshot {
		if arguments >= snapshot.minimum_arguments
			&& u64(executable.registers_and_locals_count) + u64(executable.constants.len) + u64(arguments) <= 0xffffffff
			&& snapshot.shape.matches(executable, arguments)
			&& validation_bytes_equal(snapshot.instructions, executable.instructions.data, executable.instructions.len * int(sizeof(Instruction)))
			&& validation_bytes_equal(snapshot.handlers, executable.exception_handlers.data, executable.exception_handlers.len * int(sizeof(ExceptionHandlers))) {
			// The instructions are equal, so their operand ranges are too.
			if validation_bytes_equal(snapshot.operands, executable.argument_operands.data, executable.argument_operands.len * int(sizeof(Operand))) {
				$if test {
					if validation_arity_diagnostics && use_validation_arity() && arguments != snapshot.validated_arguments { validation_arity_hits++ }
				}
				$if test {
					if validation_cache_diagnostic_for_test { validation_cache_hits_for_test++ }
				}
				return true
			}
		}
	}
	$if test {
		if validation_cache_diagnostic_for_test { validation_cache_misses_for_test++ }
	}
	return false
}

fn (executable &Executable) remember_validation(arguments u32) {
	$if test {
		if validation_cache_disabled_for_test { return }
	}
	mut owner := unsafe { &Executable(executable) }
	if owner.validation_successes < 2 { owner.validation_successes++ }
	if owner.validation_successes < 2 { return }
	mut size := executable.instructions.len * int(sizeof(Instruction)) + executable.exception_handlers.len * int(sizeof(ExceptionHandlers))
	size += executable.argument_operands.len * int(sizeof(Operand))
	if size > validation_snapshot_limit { return }
	owner.validation_snapshot = &ValidationSnapshot{
		shape:        executable.validation_shape(arguments)
		minimum_arguments: executable.minimum_validation_arguments()
		validated_arguments: arguments
		instructions: validation_copy_bytes(executable.instructions.data, executable.instructions.len * int(sizeof(Instruction)))
		handlers:     validation_copy_bytes(executable.exception_handlers.data, executable.exception_handlers.len * int(sizeof(ExceptionHandlers)))
		operands:     validation_copy_bytes(executable.argument_operands.data, executable.argument_operands.len * int(sizeof(Operand)))
	}
}
