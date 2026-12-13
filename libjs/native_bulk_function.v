module libjs

import os
import strings

const native_bulk_functions_enabled = os.getenv('VOX_LIBJS_NATIVE_WHOLE_PLANS') != '0'
const native_move_pairs_enabled = os.getenv('VOX_LIBJS_NATIVE_MOVE_PAIRS') != '0'
const native_fuse_moves_while_lowering = os.getenv('VOX_LIBJS_NATIVE_FUSE_MOVES_WHILE_LOWERING') != '0'
const native_binding_property_pairs_enabled = os.getenv('VOX_LIBJS_NATIVE_BINDING_PROPERTY_PAIRS') != '0'
const native_binding_call_pairs_enabled = os.getenv('VOX_LIBJS_NATIVE_BINDING_CALL_PAIRS') != '0'
const direct_native_bulk_lowering = os.getenv('VOX_LIBJS_DIRECT_NATIVE_BULK_LOWERING') != '0'
const native_bulk_function_minimum = 12
const native_bulk_function_primitive_base = 32
const native_plan_move = u32(7)
const native_plan_end = u32(8)
const native_plan_nop = u32(9)
const native_plan_jump = u32(10)
const native_plan_nullish = u32(11)
const native_plan_coercible = u32(12)
const native_plan_property = u32(13)
const native_plan_length = u32(14)
const native_plan_index = u32(15)
const native_plan_call = u32(16)
const native_plan_move_pair = u32(17)
const native_plan_move_branch = u32(18)
const native_plan_binding_property = u32(19)
const native_plan_nullish_equality = u32(20)
const native_plan_binding_call = u32(22)
const native_bulk_runner_parameters = '(void *state,NV *v,uint64_t *budget,uint8_t limited,uint32_t *pc,Slow slow,\n uint64_t *fast_steps,uint32_t argc,uint32_t length,const uint32_t steps[][6],const uint32_t properties[][${native_property_plan_words}])'
const native_bulk_runner_signature = 'uint32_t run_bulk_function${native_bulk_runner_parameters}'
const native_bulk_runner_definition = 'static ${native_bulk_runner_signature} {'
const native_bulk_runner_external = '__attribute__((visibility("hidden"))) ${native_bulk_runner_signature}'
const native_bulk_runner_inline = 'static inline __attribute__((always_inline)) uint32_t run_bulk_function_impl${native_bulk_runner_parameters} {'
const native_limited_without_counters = u8(2)
const native_limited_with_diagnostics = u8(3)
const native_bulk_runner_packaged_entry = '${native_bulk_runner_external} {
 if(limited==${native_limited_without_counters} && !fast_steps) {
  return run_bulk_function_impl(state,v,budget,1,pc,slow,0,argc,length,steps,properties);
 }
 return run_bulk_function_impl(state,v,budget,limited,pc,slow,fast_steps,argc,length,steps,properties);
}'

$if test {
	__global native_bulk_functions_for_test bool
}

fn use_native_bulk_functions() bool {
	$if test {
		if !native_bulk_functions_for_test { return false }
	}
	return native_bulk_functions_enabled && use_native_word_literals() && use_native_primitive_ops()
}

struct NativeBulkFunction {
	steps      [][6]u32
	properties [][native_property_plan_words]u32
	fast_count int
}

enum NativeBulkPrimitiveKind as u8 {
	none
	unary
	binary
}

const native_bulk_primitive_kinds = build_native_bulk_primitive_kinds()

fn build_native_bulk_primitive_kinds() [opcode_count]NativeBulkPrimitiveKind {
	mut kinds := [opcode_count]NativeBulkPrimitiveKind{}
	for op in native_primitive_unary_ops { kinds[int(op)] = .unary }
	for op in native_primitive_binary_ops { kinds[int(op)] = .binary }
	return kinds
}

@[inline]
fn native_bulk_primitive_kind(op OpCode, direct bool) NativeBulkPrimitiveKind {
	if direct {
		index := u32(op)
		if index >= u32(opcode_count) { return .none }
		return unsafe { (&native_bulk_primitive_kinds[0])[index] }
	}
	if op in native_primitive_binary_ops { return .binary }
	if op in native_primitive_unary_ops { return .unary }
	return .none
}

fn native_bulk_function(executable &Executable, minimum int) !NativeBulkFunction {
	count := executable.instructions.len
	if count < minimum || count != int(executable.bytecode_length) {
		return NativeBulkFunction{}
	}
	mut steps := [][6]u32{len: count}
	return lower_native_bulk_function(executable, mut steps, direct_native_bulk_lowering)
}

fn lower_native_bulk_function(executable &Executable, mut steps [][6]u32, direct bool) !NativeBulkFunction {
	count := steps.len
	if executable.instructions.len != count { return error('Invalid native plan length') }
	// The caller owns the fixed instruction stream and equally sized step
	// buffer. Property rows use their own array and cannot move either buffer.
	instructions := unsafe { &Instruction(executable.instructions.data) }
	rows := unsafe { &u32(steps.data) }
	fuse_moves := direct && native_move_pairs_enabled && native_fuse_moves_while_lowering
	mut previous_move := false
	mut properties := [][native_property_plan_words]u32{}
	mut fast_count := 0
	for offset in 0 .. count {
		instruction := if direct { unsafe { &instructions[offset] } } else { &executable.instructions[offset] }
		op := instruction.op
		pc := u32(offset)
		if op in [.jump, .jump_if_true, .jump_if_false, .jump_if_nullish]
			&& instruction.target >= u32(count) {
			return error('Jump target out of range')
		}
		mut step := [6]u32{}
		if write_native_bulk_step_output {
			write_native_bulk_step_record(instruction, executable, pc, true, mut step)!
		} else {
			step = native_bulk_step_record(instruction, executable, pc, true)!
		}
		if step[0] == 0 {
			match op {
				.mov {
					step = [native_plan_move, native_slot(instruction.dst, executable)!,
						native_slot(instruction.lhs, executable)!, u32(0), 0, 0]!
				}
				.end, .require_object_coercible {
					kind := if op == .end { native_plan_end } else { native_plan_coercible }
					step = [kind, native_slot(instruction.lhs, executable)!, u32(0), 0, 0, 0]!
				}
				.nop { step[0] = native_plan_nop }
				.jump { step = [native_plan_jump, instruction.target, u32(0), 0, 0, 0]! }
				.jump_if_nullish {
					step = [native_plan_nullish, native_slot(instruction.lhs, executable)!,
						instruction.target, u32(0), 0, 0]!
				}
				.call {
					if operands := native_call_plan_operands(instruction, executable) {
						step = [native_plan_call, operands[0], operands[1], operands[2], operands[3], operands[4]]!
						if native_binding_call_pairs_enabled && offset > 0 {
							previous := unsafe {
								if direct { rows + (offset - 1) * 6 } else { &steps[offset - 1][0] }
							}
							if unsafe { previous[0] == native_bulk_binding_step && previous[3] == operands[0] } {
								// Keep the call row for jumps, resumes and failed binding guards.
								unsafe { *previous = native_plan_binding_call }
							}
						}
					}
				}
				.get_property {
					if plan := native_property_words(instruction, executable, pc) {
						kind := if native_length_candidate(instruction, executable) {
							native_plan_length
						} else if native_index_candidate(instruction, executable) {
							native_plan_index
						} else { native_plan_property }
						step = [kind, u32(properties.len), u32(0), 0, 0, 0]!
						properties << plan
						if native_binding_property_pairs_enabled && kind == native_plan_property && offset > 0 {
							previous := unsafe {
								if direct { rows + (offset - 1) * 6 } else { &steps[offset - 1][0] }
							}
							if unsafe { *previous == native_bulk_binding_step } {
								// The original property row still handles direct entries at this PC.
								unsafe { *previous = native_plan_binding_property }
							}
						}
					}
				}
				else {
					primitive := native_bulk_primitive_kind(op, direct)
					if primitive != .none {
						if slots := native_nullish_literal_operands(instruction, executable) {
							step = [native_plan_nullish_equality, native_slot(slots[0], executable)!,
								native_slot(slots[1], executable)!, native_slot(instruction.dst, executable)!,
								u32(op == .loose_inequals), 0]!
						} else {
							right := if primitive == .binary { native_slot(instruction.rhs, executable)! } else { u32(0) }
							dynamic_nullish := native_dynamic_nullish_equality && op in [.loose_equals, .loose_inequals]
							step = [native_bulk_function_primitive_base + u32(op),
								native_slot(instruction.lhs, executable)!, right,
								native_slot(instruction.dst, executable)!, u32(dynamic_nullish), 0]!
						}
					}
				}
			}
		}
		if step[0] != 0 && step[0] != native_plan_property && step[0] != native_plan_call { fast_count++ }
		if direct {
			unsafe {
				destination := rows + offset * 6
				if fuse_moves {
					if previous_move {
						mut previous := destination - 6
						if step[0] == native_plan_move {
							previous[0] = native_plan_move_pair
							previous[3] = step[1]
							previous[4] = step[2]
						} else if step[0] in [native_bulk_jump_true_step, native_bulk_jump_false_step]
							&& step[1] == previous[1] {
							previous[0] = native_plan_move_branch
							previous[3] = step[2]
							previous[4] = u32(step[0] == native_bulk_jump_true_step)
						}
						// The scalar pass skips the tail of a fused pair.
						// When no pair matched, this row cannot be a move.
						previous_move = false
					} else {
						previous_move = step[0] == native_plan_move
					}
				}
				vmemcpy(destination, &step[0], int(sizeof(step)))
			}
		} else {
			steps[offset] = step
		}
	}
	if native_move_pairs_enabled && !fuse_moves { combine_native_move_pairs(mut steps) }
	return NativeBulkFunction{steps: steps, properties: properties, fast_count: fast_count}
}

// Keep the second row available for an explicit jump or a resumed entry.
// A fused head runs both rows only if execution arrives at the first one.
@[direct_array_access]
fn combine_native_move_pairs(mut steps [][6]u32) {
	for offset := 0; offset + 1 < steps.len; offset++ {
		first, second := steps[offset], steps[offset + 1]
		if first[0] != native_plan_move { continue }
		if second[0] == native_plan_move {
			steps[offset] = [native_plan_move_pair, first[1], first[2], second[1], second[2], u32(0)]!
			offset++
		} else if second[0] in [native_bulk_jump_true_step, native_bulk_jump_false_step]
			&& second[1] == first[1] {
			steps[offset] = [native_plan_move_branch, first[1], first[2], second[2],
				u32(second[0] == native_bulk_jump_true_step), u32(0)]!
			offset++
		}
	}
}

// A wrapper supplies immutable per-function operands. Each direct operation
// performs the same guards before charging the budget. Helpers retain control
// of exceptions and suspension, including nonsequential return positions.
fn write_native_bulk_function_runner(mut source strings.Builder) {
	source.writeln(native_call_plan_helper())
	invocation := NativeInvocation{vm: unsafe { nil }, executable: unsafe { nil }}
	activity := NativeCodeActivity{}
	activity_offset := uint(&invocation.activity) - uint(&invocation)
	pair_offset := uint(&activity.native_binding_call_pairs) - uint(&activity)
	source.writeln('${native_bulk_runner_definition}
 uint32_t current=*pc;
 PropertyRead property=properties ? property_reader(state) : 0;
 while(current<length) {
  const uint32_t *row=steps[current];
  uint32_t next=current+1;
  switch(row[0]) {
   case ${native_bulk_binding_step}: if(!binding_step(state,row+1,v,budget,limited,fast_steps)) goto fallback; break;
   case ${native_plan_binding_property}: {
    if(!binding_step(state,row+1,v,budget,limited,fast_steps)) goto fallback;
    const uint32_t *plan=properties[steps[next][1]];
    if(packed_named_step(state,plan,v,budget,limited,fast_steps,0)) { ++next; break; }
    uint32_t resumed=property(state,(void*)plan);
    if(resumed!=next+1) return resumed;
    next=resumed;
    break;
   }
   case ${native_bulk_argument_step}: if(!read_arg(v,row[1],((uint64_t)row[3]<<32)|row[2],argc,row[4],budget,limited,fast_steps)) goto fallback; break;
   case ${native_bulk_add_step}: if(!add_number_pair(v,row[1],row[2],row[3],budget,limited,fast_steps,0,state)) goto fallback; break;
   case ${native_bulk_tagged_add_step}: if(!add_number_pair(v,row[1],row[2],row[3],budget,limited,fast_steps,1,state)) goto fallback; break;
   case ${native_plan_binding_call}:
    if(!binding_step(state,row+1,v,budget,limited,fast_steps)) goto fallback;
    if(fast_steps) {
     char *activity; memcpy(&activity,(const char*)state+${activity_offset},sizeof(activity));
     if(activity) ++*(uint64_t*)(activity+${pair_offset});
    }
    /* The binding has committed. The call owns the next PC and budget charge. */
    current=next++;
    row=steps[current];
    /* fall through */
   case ${native_plan_call}: {
    PlannedCall call=planned_call_reader(state);
    uint32_t resumed=call ? call(state,current,row+1) : slow(state,current);
    if(resumed!=next) return resumed;
    break;
   }
   case ${native_bulk_jump_true_step}:
   case ${native_bulk_jump_false_step}:
   case ${native_bulk_not_step}: {
    int truth=branch_truth(v[row[1]],budget,limited,fast_steps);
    if(truth<0) goto fallback;
    if(row[0]==${native_bulk_not_step}) v[row[2]]=boolean(!truth);
    else if(truth==(row[0]==${native_bulk_jump_true_step})) next=row[2];
    break;
   }
   case ${native_plan_move}: if(!move_value(v,row[1],row[2],budget,limited,fast_steps)) goto fallback; break;
   case ${native_plan_move_pair}:
   case ${native_plan_move_branch}: {
    NV value=v[row[2]];
    if(budget_empty(budget,limited) || NV_IS_EMPTY(value)) goto fallback;
    budget_step(budget,limited,fast_steps);
    v[row[1]]=value;
    /* The move has committed. Any fallback now belongs to the second row. */
    current=next++;
    if(row[0]==${native_plan_move_pair}) {
     if(!move_value(v,row[3],row[4],budget,limited,fast_steps)) goto fallback;
    } else {
     int truth=branch_truth(value,budget,limited,fast_steps);
     if(truth<0) goto fallback;
     if(truth==(int)row[4]) next=row[3];
    }
    break;
   }
   case ${native_plan_end}:
    if(!finish_value(v,row[1],budget,limited,fast_steps)) goto fallback;
    *pc=0xfffffffe; return UINT32_MAX;
   case ${native_plan_nop}:
   case ${native_plan_jump}:
    if(!count_step(budget,limited,fast_steps)) goto fallback;
    if(row[0]==${native_plan_jump}) next=row[1];
    break;
   case ${native_plan_nullish}:
   case ${native_plan_coercible}: {
    NV value=v[row[1]];
    if(budget_empty(budget,limited) || NV_IS_EMPTY(value)) goto fallback;
    int nullish=NV_IS_NULLISH(value);
    if(nullish && row[0]==${native_plan_coercible}) goto fallback;
    budget_step(budget,limited,fast_steps);
    if(nullish) next=row[2];
    break;
   }
   case ${native_plan_nullish_equality}: {
    NV value=v[row[1]];
    if(budget_empty(budget,limited) || NV_IS_EMPTY(value) || !NV_IS_NULLISH(v[row[2]])) goto fallback;
    budget_step(budget,limited,fast_steps);
    v[row[3]]=boolean(NV_IS_NULLISH(value) ^ row[4]);
    break;
   }
   case ${native_plan_property}: {
    const uint32_t *plan=properties[row[1]];
    if(packed_named_step(state,plan,v,budget,limited,fast_steps,0)) break;
    uint32_t resumed=property(state,(void*)plan);
    if(resumed!=next) return resumed;
    break;
   }
   case ${native_plan_length}:
   case ${native_plan_index}: {
    const uint32_t *plan=properties[row[1]];
    if(!budget_empty(budget,limited)) {
     double n;
     NV result;
     if(row[0]==${native_plan_length} && property_length(state,(void*)plan,v,&n)) {
      budget_step(budget,limited,fast_steps); v[plan[3]]=num(n); break;
     }
     if(row[0]==${native_plan_index}) {
      if(property_index(state,(void*)plan,v,&result)) {
       budget_step(budget,limited,fast_steps); v[plan[3]]=result; break;
      }
      if(packed_named_step(state,plan,v,budget,limited,fast_steps,1)) break;
     }
    }
    uint32_t resumed=property(state,(void*)plan);
    if(resumed!=next) return resumed;
    break;
   }')
	for ops in [native_primitive_unary_ops, native_primitive_binary_ops] {
		for op in ops {
			if op == .add { continue }
			kind := native_bulk_function_primitive_base + u32(op)
			code := native_primitive_step_source(op, 'v[row[1]]', 'v[row[2]]', 'v[row[3]]', 'row[4]')
				.replace('SLOW', 'fallback').replace('BUDGET', 'budget_step(budget,limited,fast_steps);')
			source.writeln('case ${kind}: { if(budget_empty(budget,limited)) goto fallback; ${code} break; }')
		}
	}
	source.writeln('default: goto fallback;
  }
  current=next;
  continue;
 fallback: {
   uint32_t resumed=slow(state,current);
   if(resumed!=current+1) return resumed;
   current=resumed;
  }
 }
 if(current!=UINT32_MAX) *pc=current;
 return UINT32_MAX;
}')
}

fn native_bulk_runner_filename(preamble string) string {
	// The packaged runner adds an optimized entry to the ordinary native C
	// preamble. Changes to that entry must also identify a new bundle asset.
	identity := preamble + native_bulk_runner_inline + native_bulk_runner_packaged_entry + native_arm64_packaged_dispatch()
	return 'libjs-bulk-runner-${native_cache_digest_string(identity)}.o'
}

// The production packager runs the finished browser to emit an object source
// with the exact Value and callback layout that the runtime compiler will use.
pub fn write_native_bulk_runner_source(path string) !string {
	mut source := strings.new_builder(16384)
	write_native_preamble(mut source, true, true)
	preamble := source.str()
	os.write_file(path, preamble.replace_once(native_bulk_runner_definition, native_bulk_runner_inline)
		+ native_bulk_runner_packaged_entry + '\n' + native_arm64_packaged_dispatch())!
	return native_bulk_runner_filename(preamble)
}

fn (plan &NativeBulkFunction) write_source(mut source strings.Builder, mut tables NativeBulkTables, index int) {
	source.writeln('uint32_t vox_native_${index}(void *state,NV *v,uint64_t *budget,uint8_t limited,uint32_t *pc,Slow slow,uint64_t *fast_steps,uint32_t argc) {')
	steps := tables.write(mut source, 'steps', &plan.steps[0][0], plan.steps.len, 6, false)
	mut properties := '0'
	if plan.properties.len > 0 {
		properties = tables.write(mut source, 'properties', &plan.properties[0][0], plan.properties.len,
			native_property_plan_words, false)
	}
	source.writeln('return run_bulk_function(state,v,budget,limited,pc,slow,fast_steps,argc,${plan.steps.len}u,${steps},${properties}); }')
}
