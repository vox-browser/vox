// SPDX-License-Identifier: BSD-2-Clause
module libjs

const arm64_macho_load_commands_size = 232 + 24 + 24 + 80
const arm64_macho_sections_offset = 32 + arm64_macho_load_commands_size
const arm64_macho_branch26 = u32(2)
const arm64_macho_page21 = u32(3)
const arm64_macho_pageoff12 = u32(4)
const arm64_macho_addend = u32(10)
const arm64_macho_addend_limit = 1 << 23 // signed 24-bit relocation addend

struct NativeArm64Relocation {
	address u32
	bits    u32
}

// Emit one relocatable arm64 object. Its entry stubs leave the stack and
// return address alone. The packaged dispatch function owns the call frame
// and its unwind records. The operand table lives in a separate data section.
fn native_arm64_bulk_object(entries []NativeArm64BulkEntry, tables []u8) ![]u8 {
	if entries.len == 0 || entries.len > native_batch_receipt_limit || tables.len == 0
		|| tables.len > arm64_macho_addend_limit || tables.len % 4 != 0 {
		return error('Arm64 bulk input does not fit the relocatable object')
	}
	mut text := []u8{cap: 32 * entries.len}
	mut symbols := []u32{cap: entries.len}
	mut relocations := []NativeArm64Relocation{cap: 9 * entries.len}
	// Symbol 0 is the local constant section base. The entry symbols follow
	// in export order, and the dispatch reference is the sole undefined symbol.
	dispatch_index := u32(entries.len + 1)
	for entry in entries {
		if entry.length == 0 || entry.steps_offset < 0 || entry.steps_offset >= tables.len || entry.steps_offset % 4 != 0
			|| entry.steps_offset + 24 * int(entry.length) > tables.len
			|| entry.property_offset < -1 || entry.property_offset >= tables.len
			|| (entry.property_offset >= 0 && entry.property_offset % 4 != 0) {
			return error('Invalid arm64 bulk table offset')
		}
		symbols << u32(text.len)
		// movz w8, low16; optional movk w8, high16, lsl #16
		write_arm64_macho_words(mut text, [u32(0x52800008) | ((entry.length & 0xffff) << 5)])
		if entry.length > 0xffff {
			write_arm64_macho_words(mut text, [u32(0x72a00008) | ((entry.length >> 16) << 5)])
		}
		write_arm64_object_table_address(mut text, mut relocations, 9, u32(entry.steps_offset))
		if entry.property_offset >= 0 {
			write_arm64_object_table_address(mut text, mut relocations, 10, u32(entry.property_offset))
		} else {
			write_arm64_macho_words(mut text, [u32(0xaa1f03ea)]) // mov x10, xzr
		}
		relocations << NativeArm64Relocation{u32(text.len), arm64_macho_relocation(dispatch_index, arm64_macho_branch26, true, true)}
		write_arm64_macho_words(mut text, [u32(0x14000000)]) // b dispatch
	}
	return write_native_arm64_macho(text, tables, relocations, symbols)
}

fn write_arm64_object_table_address(mut text []u8, mut relocations []NativeArm64Relocation, reg u32, offset u32) {
	address := u32(text.len)
	relocations << NativeArm64Relocation{address, arm64_macho_relocation(0, arm64_macho_page21, true, true)}
	if offset != 0 { relocations << NativeArm64Relocation{address, arm64_macho_relocation(offset, arm64_macho_addend, false, false)} }
	relocations << NativeArm64Relocation{address + 4, arm64_macho_relocation(0, arm64_macho_pageoff12, false, true)}
	if offset != 0 { relocations << NativeArm64Relocation{address + 4, arm64_macho_relocation(offset, arm64_macho_addend, false, false)} }
	// adrp xN, table@PAGE; add xN, xN, table@PAGEOFF
	write_arm64_macho_words(mut text, [u32(0x90000000) | reg, u32(0x91000000) | (reg << 5) | reg])
}

fn arm64_macho_relocation(symbol u32, kind u32, pc_relative bool, external bool) u32 {
	// relocation_info, with r_length=2 for four-byte instructions.
	return symbol | (u32(pc_relative) << 24) | (u32(2) << 25) | (u32(external) << 27) | (kind << 28)
}

fn write_native_arm64_macho(text []u8, tables []u8, relocations []NativeArm64Relocation, entries []u32) []u8 {
	text_size := u32(text.len)
	data_size := u32(tables.len)
	section_end := u32(arm64_macho_sections_offset) + text_size + data_size
	reloc_offset := (section_end + 7) & ~u32(7)
	symbol_offset := reloc_offset + 8 * u32(relocations.len)
	symbol_count := u32(entries.len) + 2
	strings_offset := symbol_offset + symbol_count * 16
	mut strings := []u8{cap: 16 * entries.len + 64}
	strings << u8(0)
	mut symbols := []u8{cap: int(symbol_count * 16)}
	write_arm64_macho_symbol(mut symbols, mut strings, 'ltmp1', 0x020e, text_size)
	for index, address in entries {
		write_arm64_macho_symbol(mut symbols, mut strings, '_vox_native_${index}', 0x010f, address)
	}
	write_arm64_macho_symbol(mut symbols, mut strings, native_arm64_bulk_dispatch_symbol, 0x01, 0)
	for _ in 0 .. (8 - strings.len % 8) % 8 { strings << u8(0) }
	mut object := []u8{cap: int(strings_offset) + strings.len}
	// mach_header_64: MH_MAGIC_64, CPU_TYPE_ARM64, ARM64_ALL, MH_OBJECT.
	write_arm64_macho_words(mut object, [u32(0xfeedfacf), 0x0100000c, 0, 1, 4, arm64_macho_load_commands_size, 0, 0])
	// LC_SEGMENT_64 covers the regular text and const sections together.
	write_arm64_macho_words(mut object, [u32(0x19), 232, 0, 0, 0, 0, 0, 0,
		text_size + data_size, 0, arm64_macho_sections_offset, 0, text_size + data_size, 0, 7, 7, 2, 0])
	write_arm64_macho_section(mut object, '__text', 0, text_size, arm64_macho_sections_offset,
		reloc_offset, u32(relocations.len), 0x80000400)
	write_arm64_macho_section(mut object, '__const', text_size, data_size, arm64_macho_sections_offset + text_size,
		0, 0, 0)
	// LC_BUILD_VERSION declares macOS 11, the first arm64 macOS release.
	// The browser's Clang/SDK still selects the final dylib's deployment target.
	write_arm64_macho_words(mut object, [u32(0x32), 24, 1, 11 << 16, 0, 0])
	write_arm64_macho_words(mut object, [u32(2), 24, symbol_offset, symbol_count, strings_offset, u32(strings.len)])
	// LC_DYSYMTAB describes the local, defined external, and undefined groups.
	write_arm64_macho_words(mut object, [u32(11), 80, 0, 1, 1, u32(entries.len), symbol_count - 1, 1,
		0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	object << text
	object << tables
	for _ in 0 .. int(reloc_offset - section_end) { object << u8(0) }
	// Mach-O orders the relocations by descending instruction address. An
	// ADDEND record must immediately precede the relocation that uses it.
	for index := relocations.len - 1; index >= 0; index-- {
		relocation := relocations[index]
		write_arm64_macho_words(mut object, [relocation.address, relocation.bits])
	}
	object << symbols
	object << strings
	return object
}

fn write_arm64_macho_section(mut bytes []u8, name string, address u32, size u32, offset u32, relocation u32, count u32, flags u32) {
	for field in [name, '__TEXT'] {
		bytes << field.bytes()
		for _ in field.len .. 16 { bytes << u8(0) }
	}
	write_arm64_macho_words(mut bytes, [address, 0, size, 0, offset, 2, relocation, count, flags, 0, 0, 0])
}

fn write_arm64_macho_symbol(mut symbols []u8, mut strings []u8, name string, kind_and_section u32, address u32) {
	// nlist_64 packs n_type, n_sect and n_desc into the second word.
	write_arm64_macho_words(mut symbols, [u32(strings.len), kind_and_section, address, 0])
	strings << name.bytes()
	strings << u8(0)
}

fn write_arm64_macho_words(mut bytes []u8, words []u32) {
	for word in words {
		data := [u8(word), u8(word >> 8), u8(word >> 16), u8(word >> 24)]!
		unsafe { bytes.push_many(&data[0], data.len) }
	}
}
