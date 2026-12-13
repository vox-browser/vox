// SPDX-License-Identifier: BSD-2-Clause
module libjs

import math
import math.big
import os
import platform

// Binary form of compiled LibJS code for the persistent code cache
// (code_cache.v): executables and the released function records they
// create, so a later visit can run a source's compiled code without parsing
// it. Every read is bounds-checked; a loaded executable is also validated
// before it runs.

const code_cache_generic_scalar_writer = os.getenv('VOX_LIBJS_GENERIC_CACHE_SCALAR_WRITER') == '1'
const code_cache_bulk_instruction_copy = os.getenv('VOX_LIBJS_CODE_CACHE_BULK_INSTRUCTION_COPY') != '0'
const code_cache_copy_canonical_instructions = os.getenv('VOX_LIBJS_CODE_CACHE_COPY_CANONICAL_INSTRUCTIONS') != '0'
const code_cache_direct_spans = os.getenv('VOX_LIBJS_CODE_CACHE_DIRECT_SPANS') != '0'
const code_cache_share_operand_slots = os.getenv('VOX_LIBJS_CODE_CACHE_SHARE_OPERAND_SLOTS') != '0'
const code_cache_pack_utf16 = os.getenv('VOX_LIBJS_CODE_CACHE_PACK_UTF16') != '0'
const code_cache_direct_constants = os.getenv('VOX_LIBJS_CODE_CACHE_DIRECT_CONSTANTS') != '0'
const code_cache_pack_function_records = os.getenv('VOX_LIBJS_CODE_CACHE_PACK_FUNCTION_RECORDS') != '0'
const code_cache_pack_executable_fields = os.getenv('VOX_LIBJS_CODE_CACHE_PACK_EXECUTABLE_FIELDS') != '0'
const code_cache_pack_name_tables = os.getenv('VOX_LIBJS_CODE_CACHE_PACK_NAME_TABLES') != '0'
const code_cache_read_spans = os.getenv('VOX_LIBJS_CODE_CACHE_READ_SPANS') != '0'
const code_cache_instruction_padding = 30
const code_cache_register_binding_fields = 26

struct CodeWriter {
	share_operand_slots bool
mut:
	bytes []u8
	lazy_entry_scratch bool
	entry_scratch platform.ThreadScratchScope
}

// The pending-record writer usually borrows cache-owned capacity. Start
// scratch only when output growth or a temporary value needs an allocation.
fn (mut w CodeWriter) start_entry_scratch() {
	if !w.lazy_entry_scratch { return }
	w.entry_scratch = platform.begin_thread_scratch('LibJS code cache entry')
	w.lazy_entry_scratch = false
}

@[inline]
fn (mut w CodeWriter) reserve_bytes(size int) &u8 {
	start := w.bytes.len
	if size > w.bytes.cap - start {
		w.start_entry_scratch()
		unsafe { w.bytes.grow_len(size) }
	} else {
		unsafe { w.bytes.len = start + size }
	}
	return unsafe { &u8(w.bytes.data) + start }
}

@[inline]
fn (mut w CodeWriter) u8(value u8) {
	if code_cache_generic_scalar_writer {
		if w.bytes.len == w.bytes.cap { w.start_entry_scratch() }
		w.bytes << value
		return
	}
	mut destination := w.reserve_bytes(1)
	unsafe { *destination = value }
}

fn (mut w CodeWriter) bool(value bool) {
	w.u8(u8(if value { 1 } else { 0 }))
}

// A local scalar or fixed-size record cannot alias the destination array.
// Retain the ordinary array growth path when there is no room to append it.
@[inline]
fn (mut w CodeWriter) append_fixed(data &u8, size int) {
	if code_cache_generic_scalar_writer {
		if size > w.bytes.cap - w.bytes.len { w.start_entry_scratch() }
		unsafe { w.bytes.push_many(data, size) }
		return
	}
	destination := w.reserve_bytes(size)
	unsafe { C.memcpy(destination, data, uint(size)) }
}

// The caller supplies bytes owned outside this writer, so an append cannot
// overlap its destination or invalidate the source when the buffer grows.
@[inline]
fn (mut w CodeWriter) append_span(data &u8, size int) {
	if size == 0 { return }
	if !code_cache_direct_spans {
		if size > w.bytes.cap - w.bytes.len { w.start_entry_scratch() }
		unsafe { w.bytes.push_many(data, size) }
		return
	}
	destination := w.reserve_bytes(size)
	unsafe { C.memcpy(destination, data, uint(size)) }
}

fn (mut w CodeWriter) u32(value u32) {
	$if little_endian {
		w.append_fixed(unsafe { &u8(voidptr(&value)) }, int(sizeof(value)))
	} $else {
		w.u8(u8(value))
		w.u8(u8(value >> 8))
		w.u8(u8(value >> 16))
		w.u8(u8(value >> 24))
	}
}

fn (mut w CodeWriter) u64(value u64) {
	$if little_endian {
		w.append_fixed(unsafe { &u8(voidptr(&value)) }, int(sizeof(value)))
	} $else {
		w.u32(u32(value))
		w.u32(u32(value >> 32))
	}
}

fn (mut w CodeWriter) i64(value i64) {
	w.u64(u64(value))
}

fn (mut w CodeWriter) units(text Utf16String) {
	$if little_endian {
		if code_cache_pack_utf16 && code_cache_direct_spans && !code_cache_generic_scalar_writer {
			w.packed_units(text)
			return
		}
	}
	units := text.as_slice()
	w.u32(u32(units.len))
	if units.len == 0 { return }
	// Aligned, so that a reader can view the units in a mapped file.
	w.align()
	$if little_endian {
		w.append_span(unsafe { &u8(units.data) }, units.len * int(sizeof(u16)))
	} $else {
		for unit in units {
			w.u8(u8(unit))
			w.u8(u8(unit >> 8))
		}
	}
}

// The length word is followed by a pad byte only for nonempty strings
// whose code units would otherwise start at an odd offset.
fn (mut w CodeWriter) packed_units(text Utf16String) {
	count := u32(text.len())
	if count == 0 {
		w.u32(0)
		return
	}
	start := w.bytes.len
	unit_bytes := text.len() * 2
	padding := start & 1
	destination := w.reserve_bytes(4 + padding + unit_bytes)
	unsafe {
		C.memcpy(destination, &count, 4)
		if padding != 0 { destination[4] = 0 }
		C.memcpy(destination + 4 + padding, text.units, uint(unit_bytes))
	}
}

fn (mut w CodeWriter) executable_name_tables(identifiers []Utf16String, locals []Utf16String) {
	tables := [identifiers, locals]!
	$if little_endian {
		if code_cache_pack_name_tables && code_cache_pack_utf16 && code_cache_direct_spans
			&& !code_cache_generic_scalar_writer && identifiers.len + locals.len >= 4 {
			mut units := 0
			for names in tables {
				for name in names { units += name.count }
			}
			// Length words and UTF-16 spans occupy an even number of bytes.
			// Only the first nonempty name can need alignment padding.
			mut padding := if units == 0 { 0 } else { w.bytes.len & 1 }
			size := 4 * (2 + identifiers.len + locals.len) + 2 * units + padding
			mut output := w.reserve_bytes(size)
			unsafe {
				for names in tables {
					count := u32(names.len)
					C.memcpy(output, &count, 4)
					output += 4
					for name in names {
						length := u32(name.count)
						C.memcpy(output, &length, 4)
						output += 4
						if length == 0 { continue }
						if padding != 0 {
							*output = 0
							output++
							padding = 0
						}
						bytes := name.count * 2
						C.memcpy(output, name.units, uint(bytes))
						output += bytes
					}
				}
			}
			return
		}
	}
	for names in tables {
		w.u32(u32(names.len))
		for name in names { w.units(name) }
	}
}

fn (mut w CodeWriter) align() {
	if w.bytes.len & 1 == 1 { w.u8(0) }
}

@[inline]
fn (mut w CodeWriter) align_to(size int) {
	if code_cache_pack_executable_fields && !code_cache_generic_scalar_writer
		&& (size == 4 || size == 8) {
		padding := (-w.bytes.len) & (size - 1)
		if padding != 0 {
			zeros := u64(0)
			w.append_fixed(unsafe { &u8(voidptr(&zeros)) }, padding)
		}
		return
	}
	for w.bytes.len % size != 0 { w.u8(0) }
}

// Plain records, aligned so that a reader can use them in a mapped file. The
// file belongs to this executable, so their layout is the reader's.
fn (mut w CodeWriter) raw(data voidptr, count int) {
	w.align_to(8)
	w.append_span(unsafe { &u8(data) }, count)
}

fn (mut w CodeWriter) string(text string) {
	w.u32(u32(text.len))
	w.append_span(text.str, text.len)
}

fn (mut w CodeWriter) position(position Position) {
	$if little_endian {
		if !code_cache_generic_scalar_writer {
			fields := [position.line, position.column, position.offset]!
			w.append_fixed(unsafe { &u8(voidptr(&fields)) }, int(sizeof(fields)))
			return
		}
	}
	w.u32(position.line)
	w.u32(position.column)
	w.u32(position.offset)
}

struct CodeReader {
	bytes []u8
	// `bytes` outlive everything read from them, so names can be views of
	// them. Otherwise names are copies.
	views bool
	// Set while a record is created from a mapped file: its parameters stay there.
	stored &StoredFunctionRecords = unsafe { nil }
mut:
	offset int
}

@[inline]
fn (r &CodeReader) need(count int) ! {
	if count < 0 || r.offset < 0 || count > r.bytes.len - r.offset {
		return error('truncated LibJS code cache record')
	}
}

fn (mut r CodeReader) u8() !u8 {
	r.need(1)!
	value := unsafe { (&u8(r.bytes.data))[r.offset] }
	r.offset++
	return value
}

fn (mut r CodeReader) bool() !bool {
	value := r.u8()!
	if value > 1 { return error('invalid LibJS code cache flag') }
	return value == 1
}

// Callers check the full field before reading these potentially unaligned bytes.
@[inline]
fn code_cache_read_u32_le(data &u8) u32 {
	$if little_endian {
		mut value := u32(0)
		unsafe { C.memcpy(&value, data, sizeof(value)) }
		return value
	} $else {
		return unsafe { u32(data[0]) | (u32(data[1]) << 8) | (u32(data[2]) << 16) | (u32(data[3]) << 24) }
	}
}

@[inline]
fn code_cache_read_u64_le(data &u8) u64 {
	$if little_endian {
		mut value := u64(0)
		unsafe { C.memcpy(&value, data, sizeof(value)) }
		return value
	} $else {
		low := code_cache_read_u32_le(data)
		high := code_cache_read_u32_le(unsafe { data + 4 })
		return u64(low) | (u64(high) << 32)
	}
}

fn (mut r CodeReader) u32() !u32 {
	r.need(4)!
	value := code_cache_read_u32_le(unsafe { &u8(r.bytes.data) + r.offset })
	r.offset += 4
	return value
}

fn (mut r CodeReader) u64() !u64 {
	r.need(8)!
	value := code_cache_read_u64_le(unsafe { &u8(r.bytes.data) + r.offset })
	r.offset += 8
	return value
}

fn (mut r CodeReader) i64() !i64 {
	return i64(r.u64()!)
}

// A count of items at least `minimum` bytes each, checked against the rest
// of the record before anything is allocated for it.
fn (mut r CodeReader) count(minimum int) !int {
	count := int(r.u32()!)
	r.need(count * minimum)!
	return count
}

fn (mut r CodeReader) units() !Utf16String {
	count := int(r.u32()!)
	if count == 0 { return Utf16String{} }
	byte_count := count * int(sizeof(u16))
	if code_cache_read_spans {
		padding := r.offset & 1
		r.need(padding + byte_count)!
		r.offset += padding
	} else {
		r.need(byte_count)!
		r.align()!
		r.need(byte_count)!
	}
	if r.can_view() {
		$if little_endian {
			view := Utf16String{units: unsafe { &u16(voidptr(&u8(r.bytes.data) + r.offset)) }, count: count}
			r.offset += byte_count
			return view
		}
	}
	$if little_endian {
		if code_cache_read_spans {
			units := alloc_utf16_units(count)
			unsafe { C.memcpy(units, &u8(r.bytes.data) + r.offset, uint(byte_count)) }
			r.offset += byte_count
			return Utf16String{units: units, count: count}
		}
	}
	mut units := []u16{len: count}
	for index in 0 .. count {
		units[index] = u16(r.bytes[r.offset]) | (u16(r.bytes[r.offset + 1]) << 8)
		r.offset += 2
	}
	return Utf16String.from_units(units)
}

fn (r &CodeReader) can_view() bool {
	return r.views && u64(voidptr(r.bytes.data)) & 7 == 0
}

// Skips `count` records of `size` bytes written by raw(); where they start.
fn (mut r CodeReader) raw_start(count int, size int) !int {
	byte_count := count * size
	if code_cache_read_spans && byte_count >= 0 {
		padding := (8 - (r.offset & 7)) & 7
		r.need(padding + byte_count)!
		start := r.offset + padding
		r.offset = start + byte_count
		return start
	}
	for r.offset % 8 != 0 {
		r.need(1)!
		r.offset++
	}
	r.need(byte_count)!
	start := r.offset
	r.offset += byte_count
	return start
}

// View an aligned mapping or keep an independent copy of its integer records.
fn (r &CodeReader) bytecode_records_at[T](start int, count int) []T {
	if count == 0 { return array{element_size: int(sizeof(T))} }
	data := unsafe { &u8(r.bytes.data) + start }
	if !r.can_view() { return copy_bytecode_records[T](data, count) }
	return array{data: data, len: count, cap: count, element_size: int(sizeof(T))}
}

fn (mut r CodeReader) align() ! {
	if r.offset & 1 == 1 {
		r.need(1)!
		r.offset++
	}
}

fn (mut r CodeReader) string() !string {
	count := r.count(1)!
	text := r.bytes[r.offset..r.offset + count].bytestr()
	r.offset += count
	return text
}

// Compare a length-prefixed cache field without allocating a V string.
fn (mut r CodeReader) string_matches(expected string) !bool {
	count := r.count(1)!
	start := r.offset
	r.offset += count
	return count == expected.len && (count == 0
		|| unsafe { vmemcmp(&u8(r.bytes.data) + start, expected.str, count) } == 0)
}

fn (mut r CodeReader) position() !Position {
	if code_cache_read_spans {
		r.need(12)!
		fields := unsafe { &u8(r.bytes.data) + r.offset }
		r.offset += 12
		return Position{line: code_cache_read_u32_le(fields),
			column: code_cache_read_u32_le(unsafe { fields + 4 }),
			offset: code_cache_read_u32_le(unsafe { fields + 8 })}
	}
	return Position{line: r.u32()!, column: r.u32()!, offset: r.u32()!}
}

// Constants are the primitives the bytecode generator emits.
const code_value_undefined = u8(0)
const code_value_null = u8(1)
const code_value_bool = u8(2)
const code_value_int32 = u8(3)
const code_value_double = u8(4)
const code_value_string = u8(5)
const code_value_bigint = u8(6)
const code_value_empty = u8(7)

// create_string() without the copy, for text that stays mapped.
fn (mut vm VM) create_stored_string(text Utf16String, mapped bool) &PrimitiveString {
	if !mapped || text.len() <= 1 || has_short_ascii_storage(text) { return vm.create_string(text) }
	return &PrimitiveString{utf16: text}
}

fn (mut w CodeWriter) value(value Value) ! {
	if code_cache_direct_constants && !code_cache_generic_scalar_writer {
		return w.direct_constant(value)
	}
	if value.is_special_empty_value() {
		w.u8(code_value_empty)
	} else if value.is_undefined() {
		w.u8(code_value_undefined)
	} else if value.is_null() {
		w.u8(code_value_null)
	} else if value.is_boolean() {
		w.u8(code_value_bool)
		w.bool(value.as_bool())
	} else if value.is_int32() {
		w.u8(code_value_int32)
		w.u32(u32(value.as_i32()))
	} else if value.is_double() {
		w.u8(code_value_double)
		w.u64(math.f64_bits(value.as_double()))
	} else if value.is_string() {
		w.u8(code_value_string)
		w.units(value.as_string().utf16)
	} else if value.is_bigint() {
		w.start_entry_scratch()
		integer := value.as_bigint().big_integer
		bytes, _ := integer.bytes()
		w.u8(code_value_bigint)
		w.u8(u8(integer.signum + 1))
		w.u32(u32(bytes.len))
		for byte in bytes { w.u8(byte) }
	} else {
		w.start_entry_scratch()
		return error('LibJS code cache cannot store this constant')
	}
}

// Keep the serialized tag and its little-endian payload in one append. The
// destination can have any alignment, including when it is a borrowed view.
@[inline]
fn (mut w CodeWriter) constant_payload(tag u8, bits u64, size int) {
	$if little_endian {
		destination := w.reserve_bytes(1 + size)
		unsafe {
			destination[0] = tag
			C.memcpy(destination + 1, &bits, uint(size))
		}
	} $else {
		w.u8(tag)
		if size == 4 { w.u32(u32(bits)) } else { w.u64(bits) }
	}
}

fn (mut w CodeWriter) direct_constant(value Value) ! {
	bits := u64(value.bits)
	if bits >= value_i32_tag {
		w.constant_payload(code_value_int32, bits, 4)
		return
	}
	if bits >= value_double_bias {
		w.constant_payload(code_value_double, bits - value_double_bias, 8)
		return
	}
	if bits < value_cell_min {
		match bits {
			0 { w.u8(code_value_undefined) }
			value_empty_bits { w.u8(code_value_empty) }
			value_null_bits { w.u8(code_value_null) }
			value_false_bits, value_true_bits {
				encoded := [code_value_bool, u8(bits - value_false_bits)]!
				w.append_fixed(&encoded[0], encoded.len)
			}
			else {
				w.start_entry_scratch()
				return error('LibJS code cache cannot store this constant')
			}
		}
		return
	}
	match unsafe { *(&ValueTag(value.bits)) } {
		.string {
			w.u8(code_value_string)
			w.units(unsafe { (&PrimitiveString(value.bits)).utf16 })
		}
		.bigint {
			w.start_entry_scratch()
			integer := unsafe { (&BigInt(value.bits)).big_integer }
			bytes, _ := integer.bytes()
			w.u8(code_value_bigint)
			w.u8(u8(integer.signum + 1))
			w.u32(u32(bytes.len))
			w.append_span(unsafe { &u8(bytes.data) }, bytes.len)
		}
		else {
			w.start_entry_scratch()
			return error('LibJS code cache cannot store this constant')
		}
	}
}

fn (mut r CodeReader) value(mut vm VM) !Value {
	return match r.u8()! {
		code_value_empty { js_special_empty_value() }
		code_value_undefined { js_undefined() }
		code_value_null { js_null() }
		code_value_bool { Value.from_bool(r.bool()!) }
		code_value_int32 { Value.from_i32(i32(r.u32()!)) }
		code_value_double { Value.from_f64(math.f64_from_bits(r.u64()!)) }
		code_value_string { Value.from_string(vm.create_stored_string(r.units()!, r.can_view())) }
		code_value_bigint {
			signum := int(r.u8()!) - 1
			if signum < -1 || signum > 1 { return error('invalid LibJS code cache BigInt sign') }
			count := r.count(1)!
			bytes := r.bytes[r.offset..r.offset + count].clone()
			r.offset += count
			Value.from_bigint(BigInt.create(big.integer_from_bytes(bytes, big.IntegerConfig{signum: signum})))
		}
		else { return error('invalid LibJS code cache constant') }
	}
}

// What a loaded executable shares with its source: the parsed source whose
// function table its instructions index, the source text and the records the
// class compiler synthesized.
struct CodeCacheContext {
	parsed_source &ParsedSource = unsafe { nil }
	source_code   ?&SourceCode
	synthesized   []&JsFunctionData
}

// On this ABI the only gap is between the two flags and the operand range.
// Keep the field writer available for a layout with any other padding.
@[inline]
fn code_cache_has_bulk_instruction_layout() bool {
	return sizeof(Instruction) == 40 && sizeof(OpCode) == 4 && sizeof(Operand) == 4
		&& sizeof(bool) == 1 && sizeof(InstructionArguments) == 8
		&& __offsetof(Instruction, op) == 0 && __offsetof(Instruction, dst) == 4
		&& __offsetof(Instruction, lhs) == 8 && __offsetof(Instruction, rhs) == 12
		&& __offsetof(Instruction, src) == 16 && __offsetof(Instruction, identifier) == 20
		&& __offsetof(Instruction, target) == 24 && __offsetof(Instruction, strict) == 28
		&& __offsetof(Instruction, annex_b) == 29 && __offsetof(Instruction, arguments) == 32
		&& __offsetof(InstructionArguments, offset) == 0 && __offsetof(InstructionArguments, len) == 4
}

// Instructions and their compact operand slots are separate aligned regions
// in the file. Reserve both together before writing their contents.
fn (mut w CodeWriter) instructions(executable &Executable) {
	count := executable.instructions.len
	w.u32(u32(count))
	w.align_to(8)
	if count == 0 { return }
	instruction_bytes := count * int(sizeof(Instruction))
	slot_offset := (instruction_bytes + 7) & ~7
	slot_bytes := count * int(sizeof(OperandSlots))
	bases := executable.operand_bases()
	prepared := if w.share_operand_slots { executable.operand_slots_for(bases) }
		else { unsafe { &OperandSlots(nil) } }
	destination := w.reserve_bytes(slot_offset + slot_bytes)
	unsafe {
		source := &Instruction(executable.instructions.data)
		slots := &OperandSlots(voidptr(destination + slot_offset))
		if code_cache_bulk_instruction_copy && code_cache_has_bulk_instruction_layout() {
			$if arm64 && little_endian {
				if code_cache_copy_canonical_instructions {
					if prepared != nil {
						C.vox_copy_cache_instruction_rows(&u8(voidptr(source)), destination, uint(count))
						C.memcpy(slots, prepared, uint(slot_bytes))
						return
					}
					if batch_compact_operand_slots && batch_vector_operand_rows && can_vector_compact_operand_slots() {
						C.vox_copy_cache_instruction_batch(&u8(voidptr(source)), &bases[0], &u8(voidptr(slots)),
							destination, uint(count), &u8(executable.argument_operands.data),
							uint(executable.argument_operands.len), u32(OpCode.call), call_argument_workspace_capacity,
							fused_compact_move_opcode)
						if fused_compact_move_opcode != u32(OpCode.mov) { executable.mark_compact_move_pairs(slots) }
						return
					}
				}
			}
			C.memcpy(destination, source, uint(instruction_bytes))
			if prepared != nil {
				for index in 0 .. count {
					padding := destination + index * int(sizeof(Instruction)) + code_cache_instruction_padding
					padding[0] = 0
					padding[1] = 0
				}
				C.memcpy(slots, prepared, uint(slot_bytes))
				return
			}
			if batch_compact_operand_slots {
				executable.fill_compact_operand_slots(bases, slots, destination)
				return
			}
			for index in 0 .. count {
				padding := destination + index * int(sizeof(Instruction)) + code_cache_instruction_padding
				padding[0] = 0
				padding[1] = 0
				slots[index] = instruction_operand_slots(&source[index], bases, executable.argument_operands)
			}
			executable.mark_compact_move_pairs(slots)
			return
		}
		// Clear instruction padding and the gap before the slot table.
		vmemset(destination, 0, slot_offset)
		stored := &Instruction(voidptr(destination))
		for index in 0 .. count {
			instruction := &source[index]
			mut record := &stored[index]
			record.op = instruction.op
			record.dst = instruction.dst
			record.lhs = instruction.lhs
			record.rhs = instruction.rhs
			record.src = instruction.src
			record.identifier = instruction.identifier
			record.target = instruction.target
			record.strict = instruction.strict
			record.annex_b = instruction.annex_b
			record.arguments = instruction.arguments
			if prepared == nil { slots[index] = instruction_operand_slots(instruction, bases, executable.argument_operands) }
		}
		if prepared != nil {
			C.memcpy(slots, prepared, uint(slot_bytes))
		} else {
			executable.mark_compact_move_pairs(slots)
		}
	}
}

// `synthesized` maps a class field initializer record to its index in the
// source's synthesized records.
fn (mut w CodeWriter) executable(executable &Executable, synthesized map[voidptr]int) ! {
	w.units(executable.name)
	w.u32(executable.registers_and_locals_count)
	w.u32(u32(executable.constants.len))
	for constant in executable.constants { w.value(constant)! }
	w.executable_name_tables(executable.identifier_table, executable.local_variable_names)
	w.u32(executable.local_index_base)
	w.u32(u32(executable.exception_handlers.len))
	for handler in executable.exception_handlers {
		w.u32(handler.start_offset)
		w.u32(handler.end_offset)
		w.u32(handler.handler_offset)
		w.bool(handler.catches_exception)
		if depth := handler.restore_scope_depth {
			w.bool(true)
			w.u32(depth)
		} else {
			w.bool(false)
		}
	}
	w.u32(u32(executable.source_map.len))
	for entry in executable.source_map {
		w.u32(entry.bytecode_offset)
		w.bool(entry.source_range.code != none)
		w.position(entry.source_range.start)
	}
	w.u32(executable.bytecode_length)
	w.u32(u32(executable.argument_operands.len))
	w.raw(executable.argument_operands.data, executable.argument_operands.len * int(sizeof(Operand)))
	w.instructions(executable)
	w.u32(u32(executable.global_bindings.len))
	for binding in executable.global_bindings {
		w.units(binding.name)
		w.bool(binding.is_lexical)
		w.bool(binding.is_constant)
		w.bool(binding.is_annex_b)
	}
	w.u32(u32(executable.class_source_spans.len))
	for span in executable.class_source_spans {
		w.u32(span.start)
		w.u32(span.end)
	}
	w.u32(u32(executable.class_field_initializers.len))
	for record in executable.class_field_initializers {
		index := synthesized[voidptr(record)] or {
			w.start_entry_scratch()
			return error('LibJS code cache: unregistered class field initializer')
		}
		w.u32(u32(index))
	}
	w.u32(executable.starting_line)
	w.string(executable.native_cache_scope)
	w.u32(u32(executable.bytecode_source_positions.len))
	w.raw(executable.bytecode_source_positions.data, executable.bytecode_source_positions.len * int(sizeof(BytecodeSourcePosition)))
	w.u32(u32(executable.function_register_bindings.len))
	for binding in executable.function_register_bindings {
		w.function_register_binding(binding)
	}
}

@[inline]
fn (mut w CodeWriter) function_register_binding(binding FunctionRegisterBinding) {
	w.units(binding.name)
	$if little_endian {
		if code_cache_pack_executable_fields && !code_cache_generic_scalar_writer {
			mut fields := [code_cache_register_binding_fields]u8{}
			slot := binding.slot
			local_type := i64(binding.local_type)
			local_index := binding.local_index
			parameter_index := i64(binding.parameter_index)
			unsafe {
				C.memcpy(&fields[0], &slot, sizeof(slot))
				C.memcpy(&fields[4], &local_type, sizeof(local_type))
				C.memcpy(&fields[12], &local_index, sizeof(local_index))
				C.memcpy(&fields[16], &parameter_index, sizeof(parameter_index))
			}
			fields[24] = u8(binding.lexical)
			fields[25] = u8(binding.constant)
			w.append_fixed(&fields[0], fields.len)
			return
		}
	}
	w.u32(binding.slot)
	w.i64(binding.local_type)
	w.u32(binding.local_index)
	w.i64(binding.parameter_index)
	w.bool(binding.lexical)
	w.bool(binding.constant)
}

fn (mut r CodeReader) function_register_binding() !FunctionRegisterBinding {
	name := r.units()!
	if code_cache_read_spans {
		r.need(code_cache_register_binding_fields)!
		fields := unsafe { &u8(r.bytes.data) + r.offset }
		lexical, constant := unsafe { fields[24] }, unsafe { fields[25] }
		if (lexical | constant) > 1 { return error('invalid LibJS code cache flag') }
		r.offset += code_cache_register_binding_fields
		return FunctionRegisterBinding{
			name: name
			slot: code_cache_read_u32_le(fields)
			local_type: int(i64(code_cache_read_u64_le(unsafe { fields + 4 })))
			local_index: code_cache_read_u32_le(unsafe { fields + 12 })
			parameter_index: int(i64(code_cache_read_u64_le(unsafe { fields + 16 })))
			lexical: lexical == 1
			constant: constant == 1
		}
	}
	return FunctionRegisterBinding{name: name, slot: r.u32()!, local_type: int(r.i64()!),
		local_index: r.u32()!, parameter_index: int(r.i64()!), lexical: r.bool()!, constant: r.bool()!}
}

fn (mut r CodeReader) executable(mut vm VM, context CodeCacheContext) !&Executable {
	name := r.units()!
	registers := r.u32()!
	mut constants := []Value{len: r.count(1)!}
	for index in 0 .. constants.len { constants[index] = r.value(mut vm)! }
	mut identifiers := []Utf16String{len: r.count(4)!}
	for index in 0 .. identifiers.len { identifiers[index] = r.units()! }
	mut locals := []Utf16String{len: r.count(4)!}
	for index in 0 .. locals.len { locals[index] = r.units()! }
	local_index_base := r.u32()!
	mut handlers := []ExceptionHandlers{cap: r.count(14)!}
	for _ in 0 .. handlers.cap {
		start_offset := r.u32()!
		end_offset := r.u32()!
		handler_offset := r.u32()!
		catches := r.bool()!
		depth := if r.bool()! { ?u32(r.u32()!) } else { ?u32(none) }
		handlers << ExceptionHandlers{start_offset: start_offset, end_offset: end_offset,
			handler_offset: handler_offset, catches_exception: catches, restore_scope_depth: depth}
	}
	mut source_map := []SourceMapEntry{cap: r.count(17)!}
	for _ in 0 .. source_map.cap {
		offset := r.u32()!
		has_code := r.bool()!
		start := r.position()!
		source_map << SourceMapEntry{bytecode_offset: offset, source_range: SourceCodeRange{
			code: if has_code { context.source_code } else { none }
			start: start
		}}
	}
	bytecode_length := r.u32()!
	operand_count := r.count(int(sizeof(Operand)))!
	operands := r.bytecode_records_at[Operand](r.raw_start(operand_count, int(sizeof(Operand)))!, operand_count)
	instruction_count := r.count(int(sizeof(Instruction)))!
	instructions := r.bytecode_records_at[Instruction](r.raw_start(instruction_count, int(sizeof(Instruction)))!, instruction_count)
	// The executable validator checks the decoded opcodes before execution.
	slots := r.bytecode_records_at[OperandSlots](r.raw_start(instruction_count, int(sizeof(OperandSlots)))!, instruction_count)
	mut globals := []GlobalBinding{cap: r.count(7)!}
	for _ in 0 .. globals.cap {
		globals << GlobalBinding{name: r.units()!, is_lexical: r.bool()!, is_constant: r.bool()!, is_annex_b: r.bool()!}
	}
	mut spans := []ClassSourceSpan{cap: r.count(8)!}
	for _ in 0 .. spans.cap { spans << ClassSourceSpan{start: r.u32()!, end: r.u32()!} }
	mut initializers := []&JsFunctionData{cap: r.count(4)!}
	for _ in 0 .. initializers.cap {
		index := int(r.u32()!)
		if index >= context.synthesized.len { return error('invalid LibJS code cache class field initializer') }
		initializers << context.synthesized[index]
	}
	starting_line := r.u32()!
	scope := r.string()!
	position_count := r.count(int(sizeof(BytecodeSourcePosition)))!
	positions := r.bytecode_records_at[BytecodeSourcePosition](r.raw_start(position_count, int(sizeof(BytecodeSourcePosition)))!, position_count)
	mut bindings := []FunctionRegisterBinding{cap: r.count(4 + code_cache_register_binding_fields)!}
	for _ in 0 .. bindings.cap {
		bindings << r.function_register_binding()!
	}
	mut executable := &Executable{
		name: name
		registers_and_locals_count: registers
		constants: constants
		identifier_table: identifiers
		local_variable_names: locals
		local_index_base: local_index_base
		exception_handlers: handlers
		source_map: source_map
		bytecode_length: bytecode_length
		source_code: context.source_code
		instructions: instructions
		global_bindings: globals
		class_source_spans: spans
		class_field_initializers: initializers
		parsed_source: context.parsed_source
		starting_line: starting_line
		native_cache_scope: scope
		bytecode_source_positions: positions
		function_register_bindings: bindings
		argument_operands: operands
		mapped: r.can_view()
		operand_slots: slots
	}
	executable.operand_slot_instructions = executable.instructions.data
	executable.operand_slot_bases = executable.operand_bases()
	return executable
}

fn (mut w CodeWriter) identifier(identifier &Identifier) {
	w.units(*identifier.name)
	$if little_endian {
		if code_cache_pack_function_records && !code_cache_generic_scalar_writer {
			position := identifier.position
			words := [position.line, position.column, position.offset, identifier.local_index]!
			flags := [identifier.local_type, identifier.declaration_kind, u8(identifier.is_global),
				u8(identifier.is_inside_scope_with_eval), u8(identifier.is_inside_with)]!
			mut fields := [21]u8{}
			unsafe {
				C.memcpy(&fields[0], &words[0], sizeof(words))
				C.memcpy(&fields[16], &flags[0], sizeof(flags))
			}
			w.append_fixed(&fields[0], fields.len)
			return
		}
	}
	w.position(identifier.position)
	w.u32(identifier.local_index)
	w.u8(identifier.local_type)
	w.u8(identifier.declaration_kind)
	w.bool(identifier.is_global)
	w.bool(identifier.is_inside_scope_with_eval)
	w.bool(identifier.is_inside_with)
}

fn (mut r CodeReader) identifier() !&Identifier {
	name := r.units()!
	return &Identifier{
		name: &Utf16String{...name}
		position: r.position()!
		local_index: r.u32()!
		local_type: r.u8()!
		declaration_kind: r.u8()!
		is_global: r.bool()!
		is_inside_scope_with_eval: r.bool()!
		is_inside_with: r.bool()!
	}
}

// A released record: what creating and calling its function reads without
// syntax (detach_syntax()). Its body is attached by ensure_syntax().
fn (mut w CodeWriter) function_record(data &JsFunctionData) ! {
	if !data.released { return error('LibJS code cache stores only released function records') }
	if name := data.name {
		w.bool(true)
		w.identifier(name)
	} else {
		w.bool(false)
	}
	w.u32(data.source_text_start)
	w.u32(data.source_text_end)
	parameters := data.parameter_list()
	w.u32(u32(parameters.len))
	// A reader skips the parameters until the function is called.
	length := w.bytes.len
	w.u32(0)
	for parameter in parameters {
		binding := parameter.binding
		if binding !is IdentifierBinding { return error('LibJS code cache: unreleased parameter') }
		w.identifier((binding as IdentifierBinding).identifier)
		w.bool(parameter.is_rest)
	}
	w.put_u32(length, u32(w.bytes.len - length - 4))
	w.function_record_flags(data)
	for name in data.released_bound_names { w.units(name) }
}

fn (mut w CodeWriter) function_record_flags(data &JsFunctionData) {
	insights := data.parsing_insights
	$if little_endian {
		if code_cache_pack_function_records && !code_cache_generic_scalar_writer {
			length := i64(data.function_length)
			count := u32(data.released_bound_names.len)
			flags := [u8(int(data.kind)), u8(data.is_strict_mode), u8(data.is_arrow_function),
				u8(insights.uses_this), u8(insights.uses_this_from_environment),
				u8(insights.contains_direct_call_to_eval), u8(insights.might_need_arguments_object),
				u8(data.released_simple_parameters), u8(data.released_needs_arguments),
				u8(data.released_field_initializer)]!
			mut fields := [22]u8{}
			unsafe {
				C.memcpy(&fields[0], &length, sizeof(length))
				C.memcpy(&fields[8], &flags[0], sizeof(flags))
				C.memcpy(&fields[18], &count, sizeof(count))
			}
			w.append_fixed(&fields[0], fields.len)
			return
		}
	}
	w.i64(data.function_length)
	w.u8(u8(int(data.kind)))
	w.bool(data.is_strict_mode)
	w.bool(data.is_arrow_function)
	w.bool(insights.uses_this)
	w.bool(insights.uses_this_from_environment)
	w.bool(insights.contains_direct_call_to_eval)
	w.bool(insights.might_need_arguments_object)
	w.bool(data.released_simple_parameters)
	w.bool(data.released_needs_arguments)
	w.bool(data.released_field_initializer)
	w.u32(u32(data.released_bound_names.len))
}

fn (mut r CodeReader) parameters() ![]FunctionParameter {
	mut parameters := []FunctionParameter{cap: r.count(23)!}
	length := int(r.u32()!)
	start := r.offset
	for _ in 0 .. parameters.cap {
		identifier := r.identifier()!
		parameters << FunctionParameter{binding: IdentifierBinding{identifier: identifier}, is_rest: r.bool()!}
	}
	if r.offset != start + length { return error('invalid LibJS code cache parameters') }
	return parameters
}

fn (mut r CodeReader) skip_parameters() ![]FunctionParameter {
	r.u32()!
	r.offset += r.count(1)!
	return []FunctionParameter{}
}

// Whether the mapped file still holds this record's parameters.
@[inline]
fn (data &JsFunctionData) parameters_stored() bool {
	return data.stored_parameters != 0
}

// The parameters; a stored record decodes them when its function is called,
// and most functions of a page are created but never called.
@[inline]
fn (data &JsFunctionData) parameter_list() []FunctionParameter {
	if data.parameters_stored() { data.decode_parameters() }
	return data.parameters
}

fn (data &JsFunctionData) decode_parameters() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut owner := unsafe { &JsFunctionData(data) }
	mut r := CodeReader{bytes: data.stored.bytes, offset: int(data.stored_parameters), views: true}
	// The head's hash was checked when the file loaded, so this decodes.
	owner.parameters = r.parameters() or { panic('LibJS code cache: stored parameters do not decode') }
	owner.stored_parameters = 0
}

fn (mut r CodeReader) function_record() !&JsFunctionData {
	name := if r.bool()! { ?&Identifier(r.identifier()!) } else { ?&Identifier(none) }
	start := r.u32()!
	end := r.u32()!
	stored_parameters := r.offset
	parameters := if r.stored == unsafe { nil } { r.parameters()! } else { r.skip_parameters()! }
	length := int(r.i64()!)
	kind := r.u8()!
	if kind > u8(int(FunctionKind.async_generator)) { return error('invalid LibJS code cache function kind') }
	strict := r.bool()!
	arrow := r.bool()!
	insights := FunctionParsingInsights{uses_this: r.bool()!, uses_this_from_environment: r.bool()!,
		contains_direct_call_to_eval: r.bool()!, might_need_arguments_object: r.bool()!}
	simple := r.bool()!
	needs_arguments := r.bool()!
	field_initializer := r.bool()!
	mut bound := []Utf16String{len: r.count(4)!}
	for index in 0 .. bound.len { bound[index] = r.units()! }
	return &JsFunctionData{
		name: name
		source_text_start: start
		source_text_end: end
		parameters: parameters
		function_length: length
		kind: unsafe { FunctionKind(int(kind)) }
		is_strict_mode: strict
		is_arrow_function: arrow
		parsing_insights: insights
		released: true
		released_simple_parameters: simple
		released_needs_arguments: needs_arguments
		released_field_initializer: field_initializer
		released_bound_names: bound
		stored_parameters: if r.stored == unsafe { nil } { u32(0) } else { u32(stored_parameters) }
		stored: r.stored
	}
}
