module libjs

import platform

// run_executable() addresses an operand as bases[type] + index, and the bases
// depend only on the executable's frame layout. Each instruction's operand
// slots are resolved when the inline interpreter first needs them. All
// inline operands are validated and must fit in the compact frame range.
const compact_operand_slot_count = u64(1) << 16

struct OperandSlots {
	dst u16
	lhs u16
	rhs u16
	src u16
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

fn (executable &Executable) compute_operand_slots(bases [4]u32) []OperandSlots {
	mut slots := []OperandSlots{len: executable.instructions.len}
	for index, instruction in executable.instructions {
		slots[index] = OperandSlots{
			dst: u16(operand_slot(instruction.dst, bases))
			lhs: u16(operand_slot(instruction.lhs, bases))
			rhs: u16(operand_slot(instruction.rhs, bases))
			src: u16(operand_slot(instruction.src, bases))
		}
	}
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
