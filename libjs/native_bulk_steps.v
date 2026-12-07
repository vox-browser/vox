module libjs

import os
import strings

const native_bulk_binding_step = u32(1)
const native_bulk_argument_step = u32(2)
const native_bulk_add_step = u32(3)
const native_bulk_jump_true_step = u32(4)
const native_bulk_jump_false_step = u32(5)
const native_bulk_not_step = u32(6)
const native_bulk_tagged_add_step = u32(21)
const keep_inline_bulk_branches = os.getenv('VOX_LIBJS_INLINE_BULK_BRANCHES') == '1'
const write_native_bulk_step_output = os.getenv('VOX_LIBJS_NATIVE_BULK_STEP_OUTPUT') != '0'
// Small bodies keep direct calls to their operation helpers.
const native_bulk_minimum_planned_steps = 8

struct NativeBulkStepTable {
	first int
	end   int
	rows  [][6]u32
}

struct NativeBulkStepSeed {
	pc  int
	row [6]u32
}

fn native_bulk_step_record(instruction Instruction, executable &Executable, pc u32, branches bool) ![6]u32 {
	mut row := [6]u32{}
	write_native_bulk_step_record(&instruction, executable, pc, branches, mut row)!
	return row
}

// The fixed-size row is caller-owned. Only operand validation can fail.
// Keep that error return separate so the row need not be boxed in it.
@[inline]
fn write_native_bulk_step_record(instruction &Instruction, executable &Executable, pc u32, branches bool, mut row [6]u32) ! {
	match instruction.op {
		.get_binding, .get_callee_and_this {
			plan := native_binding_plan(*instruction, executable, pc) or {
				row = [6]u32{}
				return
			}
			row = [native_bulk_binding_step, plan[0], plan[1], plan[2], plan[3], plan[4]]!
		}
		.get_argument {
			dst := native_slot(instruction.dst, executable)!
			arg := u64(executable.registers_and_locals_count) + u64(executable.constants.len) + instruction.identifier
			row = [native_bulk_argument_step, dst, u32(arg), u32(arg >> 32), instruction.identifier, u32(0)]!
		}
		.add {
			dst := native_slot(instruction.dst, executable)!
			left := native_slot(instruction.lhs, executable)!
			right := native_slot(instruction.rhs, executable)!
			kind := if native_tagged_integer_addition { native_bulk_tagged_add_step } else { native_bulk_add_step }
			row = [kind, dst, left, right, u32(0), u32(0)]!
		}
		.jump_if_true, .jump_if_false, .not_op {
			if !branches {
				row = [6]u32{}
				return
			}
			src := native_slot(instruction.lhs, executable)!
			if instruction.op == .not_op {
				dst := native_slot(instruction.dst, executable)!
				row = [native_bulk_not_step, src, dst, u32(0), u32(0), u32(0)]!
			} else {
				step := if instruction.op == .jump_if_true { native_bulk_jump_true_step } else { native_bulk_jump_false_step }
				row = [step, src, instruction.target, u32(0), u32(0), u32(0)]!
			}
		}
		else { row = [6]u32{} }
	}
}

fn native_bulk_step_table(executable &Executable, branches bool) !NativeBulkStepTable {
	mut first := -1
	mut end := 0
	mut count := 0
	mut seed := [native_bulk_minimum_planned_steps]NativeBulkStepSeed{}
	mut rows := [][6]u32{}
	for pc in 0 .. executable.instructions.len {
		mut row := [6]u32{}
		if write_native_bulk_step_output {
			instruction := unsafe { &Instruction(executable.instructions.data) + pc }
			write_native_bulk_step_record(instruction, executable, u32(pc), branches, mut row)!
		} else {
			row = native_bulk_step_record(executable.instructions[pc], executable, u32(pc), branches)!
		}
		if row[0] == 0 { continue }
		count++
		end = pc + 1
		if first < 0 { first = pc }
		if rows.len == 0 {
			seed[count - 1] = NativeBulkStepSeed{pc: pc, row: row}
			if count < native_bulk_minimum_planned_steps { continue }
			rows = [][6]u32{len: executable.instructions.len - first}
			for step in seed { rows[step.pc - first] = step.row }
		} else {
			rows[pc - first] = row
		}
	}
	if count < native_bulk_minimum_planned_steps || end - first > count * 8 { return NativeBulkStepTable{} }
	return NativeBulkStepTable{first: first, end: end, rows: rows}
}

@[inline]
fn (table &NativeBulkStepTable) has(pc int) bool {
	return pc >= table.first && pc < table.end && table.rows[pc - table.first][0] != 0
}

// The helpers retain their individual guards and accounting. A zero row or a
// branch leaving the table returns to native dispatch. A failed guard returns
// the exact PC for the ordinary VM callback.
const native_bulk_planned_steps = 'static int planned_steps(void *state,NV *v,uint64_t *budget,uint8_t limited,uint64_t *fast_steps,uint32_t argc,uint32_t *next,uint32_t first,uint32_t count,const uint32_t rows[][6]) {
 uint32_t pc=*next;
 for(;;pc++) {
  const uint32_t *row=rows[pc-first];
  switch(row[0]) {
   case 0: *next=pc; return 1;
   case ${native_bulk_binding_step}: if(binding_step(state,row+1,v,budget,limited,fast_steps)) continue; break;
   case ${native_bulk_argument_step}: if(read_arg(v,row[1],((uint64_t)row[3]<<32)|row[2],argc,row[4],budget,limited,fast_steps)) continue; break;
   case ${native_bulk_add_step}: if(add_number_pair(v,row[1],row[2],row[3],budget,limited,fast_steps,0,state)) continue; break;
   case ${native_bulk_tagged_add_step}: if(add_number_pair(v,row[1],row[2],row[3],budget,limited,fast_steps,1,state)) continue; break;
   case ${native_bulk_jump_true_step}:
   case ${native_bulk_jump_false_step}: {
    int truth=branch_truth(v[row[1]],budget,limited,fast_steps);
    if(truth<0) break;
    if(truth==(row[0]==${native_bulk_jump_true_step})) {
     uint32_t target=row[2];
     if(target-first>=count) { *next=target; return 1; }
     pc=target-1;
    }
    continue;
   }
   case ${native_bulk_not_step}: {
    int truth=branch_truth(v[row[1]],budget,limited,fast_steps);
    if(truth<0) break;
    v[row[2]]=boolean(!truth);
    continue;
   }
  }
  *next=pc; return 0;
 }
}'

fn (table &NativeBulkStepTable) write_dispatch(mut source strings.Builder, mut tables NativeBulkTables, literals bool) {
	if literals {
		source.writeln('planned: {')
		steps := tables.write(mut source, 'steps', &table.rows[0][0], table.end - table.first, 6, true)
		source.writeln('if(!planned_steps(state,v,budget,limited,fast_steps,argc,&next,${table.first}u,${table.end - table.first}u,${steps})) goto fallback; goto dispatch; }')
		return
	}
	source.writeln('planned: { static const uint32_t steps[${table.end - table.first + 1}][6]={')
	for pc in table.first .. table.end {
		row := table.rows[pc - table.first]
		if row[0] != 0 {
			source.writeln('[${pc - table.first}]={${row[0]},${row[1]},${row[2]},${row[3]},${row[4]},${row[5]}},')
		}
	}
	source.writeln('}; if(!planned_steps(state,v,budget,limited,fast_steps,argc,&next,${table.first}u,${table.end - table.first}u,steps)) goto fallback; goto dispatch; }')
}
