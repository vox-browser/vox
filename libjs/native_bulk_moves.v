module libjs

import strings

struct NativeBulkMoveTable {
	first int
	end   int
	words []u32
}

// Reserve zero for the end of a run. Wider slots keep the ordinary native
// move lowering. Skip sparse tables so an isolated move cannot reserve a
// large data section in a long function.
fn native_bulk_move_table(executable &Executable) !NativeBulkMoveTable {
	mut first := -1
	mut last := -1
	mut count := 0
	mut words := []u32{}
	for pc, instruction in executable.instructions {
		if instruction.op != .mov { continue }
		dst := native_slot(instruction.dst, executable)!
		src := native_slot(instruction.lhs, executable)!
		if dst >= 0xffff || src > 0xffff { continue }
		if first < 0 {
			first = pc
			words = []u32{len: executable.instructions.len}
		}
		last = pc
		words[pc] = ((dst + 1) << 16) | src
		count++
	}
	if count < 2 || last - first + 1 > count * 8 { return NativeBulkMoveTable{} }
	return NativeBulkMoveTable{first: first, end: last + 1, words: words}
}

@[inline]
fn (table &NativeBulkMoveTable) has(pc int) bool {
	return pc >= table.first && pc < table.end && table.words[pc] != 0
}

const native_bulk_move_helper = 'static int move_values(NV *v,uint64_t *budget,uint8_t limited,uint64_t *fast_steps,uint32_t *next,uint32_t first,const uint32_t *slots) {
 uint32_t pc=*next;
 for(;;pc++) {
  uint32_t slot=slots[pc-first];
  if(!slot) { *next=pc; return 1; }
  if(limited && !*budget) { *next=pc; return 0; }
  NV value=v[slot & UINT16_MAX];
  if(NV_IS_EMPTY(value)) { *next=pc; return 0; }
  ${native_fast_budget_check}
  v[(slot >> 16)-1]=value;
 }
}'

fn (table &NativeBulkMoveTable) write_dispatch(mut source strings.Builder, mut tables NativeBulkTables, literals bool) {
	// The final slot and any gaps default to zero. Both end the native loop
	// before it reads or charges the instruction at that position.
	if literals {
		source.writeln('moves: {')
		slots := tables.write(mut source, 'slots', &table.words[table.first], table.end - table.first, 1, true)
		source.writeln('if(!move_values(v,budget,limited,fast_steps,&next,${table.first}u,${slots})) goto fallback; goto dispatch; }')
		return
	}
	source.writeln('moves: { static const uint32_t slots[${table.end - table.first + 1}]={')
	for pc in table.first .. table.end {
		word := table.words[pc]
		if word != 0 { source.writeln('[${pc - table.first}]=${word}u,') }
	}
	source.writeln('}; if(!move_values(v,budget,limited,fast_steps,&next,${table.first}u,slots)) goto fallback; goto dispatch; }')
}
