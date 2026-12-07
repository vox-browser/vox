// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import strings

const native_direct_arm64_table_rows = os.getenv('VOX_LIBJS_NATIVE_DIRECT_TABLE_ROWS') != '0'
const native_reserve_arm64_steps = os.getenv('VOX_LIBJS_NATIVE_RESERVE_ARM64_STEPS') != '0'
const native_arm64_step_row_size = int(sizeof([6]u32))

// NativeEntry passes eight arguments in registers. Darwin arm64 puts the
// runner's added u32 and two pointers at stack offsets 0, 8 and 16. Each
// entry prepares those three arguments and tail-branches to one frame.
const native_arm64_bulk_dispatch_body = '.cfi_startproc
sub sp, sp, #48
.cfi_def_cfa_offset 48
stp x29, x30, [sp, #32]
.cfi_offset w29, -16
.cfi_offset w30, -8
add x29, sp, #32
.cfi_def_cfa w29, 16
str w8, [sp]
stp x9, x10, [sp, #8]
bl _run_bulk_function
ldp x29, x30, [sp, #32]
.cfi_def_cfa sp, 48
.cfi_restore w29
.cfi_restore w30
add sp, sp, #48
.cfi_def_cfa_offset 0
ret
.cfi_endproc'

const native_arm64_bulk_dispatch = '.text\n.p2align 2\nL_vox_run:\n${native_arm64_bulk_dispatch_body}'
const native_arm64_bulk_dispatch_symbol = '_vox_arm64_bulk_dispatch'

struct NativeArm64BulkEntry {
	length          u32
	steps_offset    int
	property_offset int = -1
}

fn native_arm64_packaged_dispatch() string {
	$if macos && arm64 {
		assembly := '.text\n.p2align 2\n.globl ${native_arm64_bulk_dispatch_symbol}\n${native_arm64_bulk_dispatch_symbol}:\n${native_arm64_bulk_dispatch_body}\n'
		return '\n__asm__("' + assembly.replace('\n', r'\n') + '");\n'
	} $else {
		return ''
	}
}

fn native_arm64_operand_tables(executables []&Executable, mut tables NativeBulkTables) !([]NativeArm64BulkEntry, int) {
	if native_reserve_arm64_steps && native_direct_arm64_table_rows {
		mut capacity := tables.data.len
		for executable in executables {
			count := executable.instructions.len
			if count > (max_int - capacity) / native_arm64_step_row_size {
				return error('Native step table exceeds array capacity')
			}
			capacity += count * native_arm64_step_row_size
		}
		// All fixed-width step rows are known now. Property rows are
		// appended only when lowering emits them.
		tables.data.ensure_cap(capacity)
	}
	mut entries := []NativeArm64BulkEntry{cap: executables.len}
	mut fast_count := 0
	for executable in executables {
		steps := tables.data.len
		property_rows, lowered := append_native_arm64_step_rows(executable, mut tables)!
		mut properties := -1
		if property_rows.len > 0 {
			properties = tables.data.len
			tables.append_words(&property_rows[0][0], property_rows.len, native_property_plan_words, false)
		}
		entries << NativeArm64BulkEntry{length: u32(executable.instructions.len), steps_offset: steps, property_offset: properties}
		fast_count += lowered
	}
	return entries, fast_count
}

fn append_native_arm64_step_rows(executable &Executable, mut tables NativeBulkTables) !([][native_property_plan_words]u32, int) {
	count := executable.instructions.len
	if count == 0 || count != int(executable.bytecode_length) { return error('Invalid native plan length') }
	start := tables.data.len
	row_size := native_arm64_step_row_size
	if !native_direct_arm64_table_rows || start % int(sizeof(u32)) != 0 {
		plan := native_bulk_function(executable, 1)!
		tables.append_words(&plan.steps[0][0], count, 6, false)
		return plan.properties, plan.fast_count
	}
	if count > (max_int - start) / row_size { return error('Native step table exceeds array capacity') }
	// The batch owns this aligned byte vector. Fill every new row in place
	// before an appended property table can move its storage.
	mut steps := [][6]u32{}
	unsafe {
		tables.data.grow_len(count * row_size)
		steps = array{
			data: &u8(tables.data.data) + start
			len: count
			cap: count
			element_size: row_size
		}
	}
	plan := lower_native_bulk_function(executable, mut steps, direct_native_bulk_lowering) or {
		unsafe { tables.data.len = start }
		return err
	}
	tables.offsets << start
	return plan.properties, plan.fast_count
}

// Both linker fallbacks use the same table bytes and optimized runner.
fn native_arm64_bulk_text(entries []NativeArm64BulkEntry, table_size int, preamble string) (string, string) {
	mut source := strings.new_builder(preamble.len + 256 * entries.len)
	source.write_string(preamble)
	mut assembly := strings.new_builder(256 * entries.len)
	assembly.writeln(native_arm64_bulk_dispatch)
	mut table_index := 0
	for index, entry in entries {
		steps := table_index
		table_index++
		source.writeln('uint32_t vox_native_${index}(void *state,NV *v,uint64_t *budget,uint8_t limited,uint32_t *pc,Slow slow,uint64_t *fast_steps,uint32_t argc) {')
		step_symbol := native_binary_table_declaration(mut source, steps, int(entry.length), 6)
		mut property_symbol := '0'
		assembly.writeln('.globl _vox_native_${index}
_vox_native_${index}:
movz w8, #${entry.length & 0xffff}')
		if entry.length > 0xffff { assembly.writeln('movk w8, #${entry.length >> 16}, lsl #16') }
		assembly.writeln('adrp x9, L_vox_table_${steps}@PAGE
add x9, x9, L_vox_table_${steps}@PAGEOFF')
		if entry.property_offset >= 0 {
			end := if index + 1 < entries.len { entries[index + 1].steps_offset } else { table_size }
			count := (end - entry.property_offset) / (4 * native_property_plan_words)
			property_symbol = native_binary_table_declaration(mut source, table_index, count, native_property_plan_words)
			assembly.writeln('adrp x10, L_vox_table_${table_index}@PAGE
add x10, x10, L_vox_table_${table_index}@PAGEOFF')
			table_index++
		} else {
			assembly.writeln('mov x10, xzr')
		}
		source.writeln('return run_bulk_function(state,v,budget,limited,pc,slow,fast_steps,argc,${entry.length}u,${step_symbol},${property_symbol}); }')
		assembly.writeln('b L_vox_run')
	}
	return source.str(), assembly.str()
}

fn (tables &NativeBulkTables) assembly_storage_source(path string) string {
	mut source := strings.new_builder(128 + 40 * tables.offsets.len)
	source.write_string('.section __TEXT,__const\n.p2align 2\nL_vox_tables:\n.incbin "')
	for byte in path { write_native_literal_byte(mut source, byte) }
	source.writeln('"')
	for index, offset in tables.offsets {
		source.writeln('L_vox_table_${index} = L_vox_tables+${offset}')
	}
	return source.str()
}
