module libjs

import os
import platform

#include "@VMODROOT/libjs/compact_operand_rows.h"

fn C.vox_compact_operand_row(&u8, &u32, &u8)
fn C.vox_compact_operand_batch(&u8, &u32, &u8, &u8, uint, &u8, uint, u32, u32, u32)
fn C.vox_copy_cache_instruction_rows(&u8, &u8, uint)
fn C.vox_copy_cache_instruction_batch(&u8, &u32, &u8, &u8, uint, &u8, uint, u32, u32, u32)
fn C.vox_write_native_key_instruction_rows(&u8, uint, &u8, uint, &u8, uint) uint

// run_executable() addresses an operand as bases[type] + index, and the bases
// depend only on the executable's frame layout. Each instruction's operand
// slots are resolved when the inline interpreter first needs them. All
// inline operands are validated and must fit in the compact frame range.
const compact_operand_slot_count = u64(1) << 16
const batch_compact_operand_slots = os.getenv('VOX_LIBJS_BATCH_COMPACT_OPERAND_SLOTS') != '0'
const vector_compact_operand_slots = os.getenv('VOX_LIBJS_VECTOR_COMPACT_OPERAND_SLOTS') != '0'
const batch_vector_operand_rows = os.getenv('VOX_LIBJS_BATCH_VECTOR_OPERAND_ROWS') != '0'
const compact_move_pair_tag = u16(0)
const fused_compact_move_opcode = if interpreted_move_pairs && direct_interpreted_moves
	&& os.getenv('VOX_LIBJS_FUSE_COMPACT_MOVE_HINTS') == '1' { u32(OpCode.mov) } else { u32(0xffffffff) }

struct OperandSlots {
	dst u16
	lhs u16
	rhs u16
	src u16 // Call stores an argument span. Move can store an adjacent-move hint.
}

// Operand.validated_slot()'s per-type bases, indexed by the operand tag.
@[inline]
fn (executable &Executable) operand_bases() [4]u32 {
	return [u32(0), executable.local_index_base, executable.registers_and_locals_count,
		executable.registers_and_locals_count + u32(executable.constants.len)]!
}

@[inline]
fn operand_slot(operand Operand, bases [4]u32) u32 {
	kind := operand.raw >> 29
	if kind > 3 { return 0xffffffff }
	return bases[kind] + (operand.raw & 0x1fffffff)
}

@[inline]
fn instruction_operand_slots(instruction &Instruction, bases [4]u32, operands []Operand) OperandSlots {
	return OperandSlots{
		dst: u16(operand_slot(instruction.dst, bases))
		lhs: u16(operand_slot(instruction.lhs, bases))
		rhs: u16(operand_slot(instruction.rhs, bases))
		src: if instruction.op == .call { compact_call_argument_span(instruction.arguments, bases, operands) }
		else { u16(operand_slot(instruction.src, bases)) }
	}
}

// Call has no src operand. A nonzero entry names a contiguous slice of
// pre-argument frame slots, with zero selecting ordinary argument resolution.
fn compact_call_argument_span(arguments InstructionArguments, bases [4]u32, operands []Operand) u16 {
	count := arguments.len
	if count == 0 || count > call_argument_workspace_capacity
		|| u64(arguments.offset) + count > u64(operands.len) { return 0 }
	start := unsafe { &Operand(operands.data) + arguments.offset }
	first := operand_slot(unsafe { start[0] }, bases)
	if first >= 0xffff || u64(first) + count > u64(bases[3]) { return 0 }
	for index in u32(1) .. count {
		if operand_slot(unsafe { start[index] }, bases) != first + index { return 0 }
	}
	return u16(first + 1)
}

@[inline]
fn compact_operand_slot(operand Operand, bases &u32) u16 {
	kind := operand.raw >> 29
	if kind > 3 { return 0xffff }
	// The tag check bounds the four-base table, and only the low bits of
	// the encoded index survive when writing a compact slot.
	return u16(unsafe { bases[kind] } + operand.raw)
}

// Both callers reserve an aligned slot row for each source instruction. The
// cache writer can also clear padding in its already-copied 40-byte records.
fn (executable &Executable) fill_compact_operand_slots(bases [4]u32, output &OperandSlots, copied_instructions &u8) {
	count := executable.instructions.len
	if can_vector_compact_operand_slots() {
		if batch_vector_operand_rows {
			unsafe {
				C.vox_compact_operand_batch(&u8(executable.instructions.data), &bases[0],
					&u8(output), copied_instructions, uint(count), &u8(executable.argument_operands.data),
					uint(executable.argument_operands.len), u32(OpCode.call), call_argument_workspace_capacity,
					fused_compact_move_opcode)
			}
			if fused_compact_move_opcode != u32(OpCode.mov) { executable.mark_compact_move_pairs(output) }
			return
		}
		executable.fill_vector_operand_slots(bases, output, copied_instructions)
		executable.mark_compact_move_pairs(output)
		return
	}
	unsafe {
		instructions := &Instruction(executable.instructions.data)
		for index in 0 .. count {
			instruction := instructions + index
			src := if instruction.op == .call {
				compact_call_argument_span(instruction.arguments, bases, executable.argument_operands)
			} else {
				compact_operand_slot(instruction.src, &bases[0])
			}
			output[index] = OperandSlots{
				dst: compact_operand_slot(instruction.dst, &bases[0])
				lhs: compact_operand_slot(instruction.lhs, &bases[0])
				rhs: compact_operand_slot(instruction.rhs, &bases[0])
				src: src
			}
			if copied_instructions != nil {
				padding := copied_instructions + index * int(sizeof(Instruction)) + code_cache_instruction_padding
				padding[0] = 0
				padding[1] = 0
			}
		}
	}
	executable.mark_compact_move_pairs(output)
}

fn (executable &Executable) mark_compact_move_pairs(output &OperandSlots) {
	if !interpreted_move_pairs || !direct_interpreted_moves { return }
	instructions := unsafe { &Instruction(executable.instructions.data) }
	mut next_is_move := false
	for index := executable.instructions.len - 1; index >= 0; index-- {
		is_move := unsafe { instructions[index].op == .mov }
		if is_move {
			// Move has only one input. Its unused src slot can mark the
			// next opcode without widening the shared operand table.
			unsafe { output[index].src = if next_is_move { compact_move_pair_tag } else { u16(0xffff) } }
		}
		next_is_move = is_move
	}
}

@[inline]
fn can_vector_compact_operand_slots() bool {
	$if arm64 && little_endian {
		return vector_compact_operand_slots && code_cache_has_bulk_instruction_layout()
			&& __offsetof(Operand, raw) == 0 && sizeof(OperandSlots) == 8
			&& __offsetof(OperandSlots, dst) == 0 && __offsetof(OperandSlots, lhs) == 2
			&& __offsetof(OperandSlots, rhs) == 4 && __offsetof(OperandSlots, src) == 6
	} $else {
		return false
	}
}

fn (executable &Executable) fill_vector_operand_slots(bases [4]u32, output &OperandSlots, copied_instructions &u8) {
	count := executable.instructions.len
	unsafe {
		instructions := &Instruction(executable.instructions.data)
		for index in 0 .. count {
			instruction := instructions + index
			mut row := output + index
			C.vox_compact_operand_row(&u8(voidptr(&instruction.dst)), &bases[0], &u8(voidptr(row)))
			if instruction.op == .call {
				row.src = compact_call_argument_span(instruction.arguments, bases, executable.argument_operands)
			}
			if copied_instructions != nil {
				padding := copied_instructions + index * int(sizeof(Instruction)) + code_cache_instruction_padding
				padding[0] = 0
				padding[1] = 0
			}
		}
	}
}

fn (executable &Executable) compute_operand_slots(bases [4]u32) []OperandSlots {
	count := executable.instructions.len
	slots := new_bytecode_records[OperandSlots](count)
	if batch_compact_operand_slots {
		executable.fill_compact_operand_slots(bases, unsafe { &OperandSlots(slots.data) }, unsafe { nil })
		return slots
	}
	unsafe {
		instructions := &Instruction(executable.instructions.data)
		output := &OperandSlots(slots.data)
		for index in 0 .. count {
			output[index] = instruction_operand_slots(&instructions[index], bases, executable.argument_operands)
		}
	}
	executable.mark_compact_move_pairs(unsafe { &OperandSlots(slots.data) })
	return slots
}

fn (executable &Executable) operand_slots_for(bases [4]u32) &OperandSlots {
	if executable.operand_slots.len != executable.instructions.len
		|| executable.operand_slot_instructions != executable.instructions.data
		|| executable.operand_slot_bases[0] != bases[0] || executable.operand_slot_bases[1] != bases[1]
		|| executable.operand_slot_bases[2] != bases[2] || executable.operand_slot_bases[3] != bases[3] {
		persistent := platform.enter_persistent()
		slots := executable.compute_operand_slots(bases)
		platform.leave_persistent(persistent)
		mut owner := unsafe { &Executable(executable) }
		owner.operand_slots = slots
		owner.operand_slot_instructions = executable.instructions.data
		owner.operand_slot_bases = bases
	}
	return unsafe { &OperandSlots(executable.operand_slots.data) }
}
