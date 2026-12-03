// SPDX-License-Identifier: BSD-2-Clause
module libjs

import strings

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
		assembly := '.text\n.p2align 2\n.private_extern ${native_arm64_bulk_dispatch_symbol}\n${native_arm64_bulk_dispatch_symbol}:\n${native_arm64_bulk_dispatch_body}\n'
		return '\n__asm__("' + assembly.replace('\n', r'\n') + '");\n'
	} $else {
		return ''
	}
}

// The C fallback and assembly use the same plan records, table bytes and
// runner. A compiler or assembler failure can still compile the full C file.
fn native_arm64_bulk_sources(executables []&Executable, preamble string, mut tables NativeBulkTables) !(string, string, int, []NativeArm64BulkEntry) {
	mut source := strings.new_builder(preamble.len + 256 * executables.len)
	source.write_string(preamble)
	mut assembly := strings.new_builder(256 * executables.len)
	mut entries := []NativeArm64BulkEntry{cap: executables.len}
	assembly.writeln(native_arm64_bulk_dispatch)
	mut fast_count := 0
	for index, executable in executables {
		plan := native_bulk_function(executable, 1)!
		if plan.steps.len == 0 { return error('Invalid native plan length') }
		steps := tables.offsets.len
		plan.write_source(mut source, mut tables, index)
		entries << NativeArm64BulkEntry{
			length: u32(plan.steps.len)
			steps_offset: tables.offsets[steps]
			property_offset: if plan.properties.len > 0 { tables.offsets[steps + 1] } else { -1 }
		}
		assembly.writeln('.globl _vox_native_${index}
_vox_native_${index}:
movz w8, #${plan.steps.len & 0xffff}')
		if plan.steps.len > 0xffff { assembly.writeln('movk w8, #${plan.steps.len >> 16}, lsl #16') }
		assembly.writeln('adrp x9, L_vox_table_${steps}@PAGE
add x9, x9, L_vox_table_${steps}@PAGEOFF')
		if plan.properties.len > 0 {
			assembly.writeln('adrp x10, L_vox_table_${steps + 1}@PAGE
add x10, x10, L_vox_table_${steps + 1}@PAGEOFF')
		} else {
			assembly.writeln('mov x10, xzr')
		}
		assembly.writeln('b L_vox_run')
		fast_count += plan.fast_count
	}
	return source.str(), assembly.str(), fast_count, entries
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
