// SPDX-License-Identifier: BSD-2-Clause
module libjs

import hash
import math

const code_cache_probe_source = '
var big = 12345678901234567890123n, neg = -big, ratio = 0.125, flag = true, nothing = null;
function* counter(limit = 3, ...rest) { for (let i = 0; i < limit; i++) yield i + rest.length; }
async function later(value) { try { return await value; } catch (error) { return error; } finally { flag = !flag; } }
class Shape { static count = 0; side = 2; #secret = "s"; constructor(name) { this.name = name; Shape.count++; }
  area() { return this.side * this.side; } get secret() { return this.#secret; } static { Shape.ready = true; } }
class Square extends Shape { area() { return super.area() + 1; } }
function tag(strings, ...values) { return strings.raw.join("|") + values.join(","); }
function shapes({ a, b: [c, d] = [1, 2] }, e = a + 1) {
  const pattern = /x(\\d+)/gi; label: for (const key in { a, c }) { if (key) continue label; }
  return [a, c, d, e, pattern.source, tag`one\${a}two\${e}`].join(";");
}
var square = new Square("sq");
[...counter(2, 9)].join(",") + "/" + square.area() + "/" + square.secret + "/" + shapes({ a: 5 }) + "/" + String(big) + String(neg) + ratio + nothing
'

fn test_cache_utf16_fields_preserve_empty_lengths_alignment_and_raw_units() {
	text := utf16_string_from_code_units([u16(0x61), 0, 0xd800, 0xfffe])
	for capacity in [0, 8, 32] {
		mut writer := CodeWriter{bytes: []u8{cap: capacity}}
		writer.units(text)
		writer.u8(0x42)
		writer.units(Utf16String{})
		writer.units(text)
		writer.u8(0x7f)
		assert writer.bytes == [
			u8(4), 0, 0, 0, 0x61, 0, 0, 0, 0, 0xd8, 0xfe, 0xff,
			0x42, 0, 0, 0, 0,
			4, 0, 0, 0, 0, 0x61, 0, 0, 0, 0, 0xd8, 0xfe, 0xff, 0x7f,
		]
		mut reader := CodeReader{bytes: writer.bytes, views: true}
		assert reader.units()! == text
		assert reader.u8()! == 0x42
		assert reader.units()!.len() == 0
		assert reader.units()! == text
		assert reader.u8()! == 0x7f
	}
}

fn test_cache_direct_constants_keep_serialized_tags_and_payload_bits() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	text := utf16_string_from_code_units([u16(0x61), 0, 0xd800, 0xfffe])
	integer := string_to_bigint(utf16_string('-18446744073709551617'))?
	values := [js_undefined(), js_special_empty_value(), js_null(), Value.from_bool(false),
		Value.from_bool(true), Value.from_i32(-2147483647 - 1), Value.from_i32(2147483647),
		Value.from_f64(-0.0), Value.from_f64(0.125), Value.from_f64(math.nan()),
		Value.from_f64(math.inf(-1)), Value.from_string(vm.create_string(text)), Value.from_bigint(integer)]
	for capacity in [0, 7, 128] {
		mut writer := CodeWriter{bytes: []u8{cap: capacity}}
		writer.u8(0x42)
		for value in values { writer.value(value)! }
		assert writer.bytes[1..16] == [u8(0), 7, 1, 2, 0, 2, 1, 3, 0, 0, 0, 128, 3, 255, 255]
		mut reader := CodeReader{bytes: writer.bytes, offset: 1}
		for value in values { assert same_value(reader.value(mut vm)!, value) }
		assert reader.offset == writer.bytes.len
		before := writer.bytes.len
		if _ := writer.value(Value.from_object(vm.global_object())) {
			assert false, 'an object was accepted as a persistent constant'
		}
		assert writer.bytes.len == before
	}
}

fn code_cache_round_trip(executable &Executable, context CodeCacheContext, synthesized map[voidptr]int, mut vm VM) {
	mut writer := CodeWriter{}
	writer.executable(executable, synthesized) or { panic(err) }
	mut reader := CodeReader{bytes: writer.bytes}
	decoded := reader.executable(mut vm, context) or { panic(err) }
	assert reader.offset == writer.bytes.len
	decoded.validate(0) or { panic('decoded executable failed validation: ${err}') }
	mut again := CodeWriter{}
	again.executable(decoded, synthesized) or { panic(err) }
	assert again.bytes == writer.bytes

	mut framed := CodeWriter{}
	framed.u8(1)
	framed.sized_executable(executable, synthesized) or { panic(err) }
	assert framed.bytes[..8] == [u8(1), 0, 0, 0, 0, 0, 0, 0]
	mut header := CodeReader{bytes: framed.bytes, offset: 8}
	length := header.u32() or { panic(err) }
	reserved := header.u32() or { panic(err) }
	digest := header.u64() or { panic(err) }
	assert length == u32(writer.bytes.len)
	assert reserved == 0
	assert digest == hash.sum64(writer.bytes, code_cache_hash_seed)
	assert framed.bytes[header.offset..] == writer.bytes
}

fn test_sized_executable_rolls_back_an_unregistered_initializer() {
	mut writer := CodeWriter{}
	writer.u8(42)
	executable := &Executable{class_field_initializers: [&JsFunctionData{}]}
	if _ := writer.sized_executable(executable, map[voidptr]int{}) {
		assert false, 'an unregistered initializer was written'
	}
	assert writer.bytes == [u8(42)]
}

fn test_cached_instruction_and_slot_regions_keep_their_alignment() {
	call := Instruction{
		op: .call
		dst: Operand.local(0)
		lhs: Operand.constant(0)
		rhs: Operand.argument(1)
		src: Operand.register(5)
		strict: true
		arguments: InstructionArguments{offset: 2, len: 1}
	}
	executable := &Executable{
		registers_and_locals_count: 9
		local_index_base: 7
		constants: [js_undefined()]
		instructions: [call]
		argument_operands: [Operand.register(4), Operand.register(5), Operand.local(0)]
	}
	if code_cache_has_bulk_instruction_layout() {
		unsafe {
			padding := &u8(executable.instructions.data) + 30
			padding[0] = 0xab
			padding[1] = 0xcd
		}
	}
	mut writer := CodeWriter{}
	writer.u8(42)
	writer.instructions(executable)
	writer.u8(99)
	assert writer.bytes[..8] == [u8(42), 1, 0, 0, 0, 0, 0, 0]
	mut reader := CodeReader{bytes: writer.bytes, offset: 1}
	count := reader.u32()!
	assert count == 1
	instruction_start := reader.raw_start(1, int(sizeof(Instruction)))!
	assert instruction_start == 8
	if code_cache_has_bulk_instruction_layout() {
		assert writer.bytes[instruction_start + 30..instruction_start + 32] == [u8(0), 0]
		unsafe {
			original := &u8(executable.instructions.data) + 30
			assert original[0] == 0xab && original[1] == 0xcd
		}
	}
	assert reader.bytecode_records_at[Instruction](instruction_start, 1) == [call]
	slot_start := reader.raw_start(1, int(sizeof(OperandSlots)))!
	assert slot_start % 8 == 0
	assert reader.bytecode_records_at[OperandSlots](slot_start, 1) == [OperandSlots{7, 9, 11, 8}]
	view_reader := CodeReader{bytes: writer.bytes, views: true}
	assert view_reader.can_view()
	view := view_reader.bytecode_records_at[Instruction](instruction_start, 1)
	assert view == [call]
	assert view.data == unsafe { &u8(writer.bytes.data) + instruction_start }
	assert reader.u8()! == 99
	assert reader.offset == writer.bytes.len
	assert executable.operand_slots.len == 0
	mut shared := CodeWriter{share_operand_slots: true}
	shared.u8(42)
	shared.instructions(executable)
	shared.u8(99)
	assert shared.bytes == writer.bytes
	assert executable.operand_slots == [OperandSlots{7, 9, 11, 8}]
	assert voidptr(executable.operand_slots_for(executable.operand_bases())) == executable.operand_slots.data
}

fn test_compiled_code_and_released_records_round_trip() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	// Only releasable (large) sources register synthesized records; the cache
	// stores only such sources.
	parsed_probe := parse_source_releasable(code_cache_probe_source + '/*' + 'x'.repeat(20000) + '*/', .script, ParseOptions{})
	mut script := &Script{realm: vm.realm(), filename: 'probe.js', parsed: parsed_probe, is_strict_mode: parsed_probe.is_strict_mode}
	assert vm.run(mut script)!.as_string().str() == '1,2/5/s/5;1;2;6;x(\\d+);one|two|5,6/12345678901234567890123-123456789012345678901230.125null'
	parsed := script.parsed
	mut synthesized := map[voidptr]int{}
	for index, record in parsed.synthesized_records { synthesized[voidptr(record)] = index }
	top := script.cached_executable or { panic('the script compiled') }
	context := CodeCacheContext{parsed_source: parsed, source_code: top.source_code, synthesized: parsed.synthesized_records}
	code_cache_round_trip(top, context, synthesized, mut vm)
	mut functions := 0
	for entry in parsed.function_table.entries {
		data := entry or { continue }
		mut cached := vm.realm().function_executable_cache[voidptr(data)] or { continue }
		for {
			code_cache_round_trip(cached.executable, context, synthesized, mut vm)
			functions++
			if cached.alternate == unsafe { nil } { break }
			cached = *cached.alternate
		}
	}
	assert functions >= 8
	// Released records round-trip too, including complex parameter lists.
	parsed.release_syntax()
	for entry in parsed.function_table.entries {
		data := entry or { continue }
		if !data.released { continue }
		mut writer := CodeWriter{}
		writer.function_record(data)!
		mut reader := CodeReader{bytes: writer.bytes}
		decoded := reader.function_record()!
		mut again := CodeWriter{}
		again.function_record(decoded)!
		assert again.bytes == writer.bytes
		assert decoded.simple_parameters() == data.simple_parameters()
	}
}

fn test_truncated_records_are_rejected() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function f(a) { return a + "x" } f(1)', vm.realm(), 'cut.js', unsafe { nil })!
	vm.run(mut script)!
	top := script.cached_executable or { panic('the script compiled') }
	mut writer := CodeWriter{}
	writer.executable(top, map[voidptr]int{})!
	for length in [0, 3, writer.bytes.len / 2, writer.bytes.len - 1] {
		mut reader := CodeReader{bytes: writer.bytes[..length]}
		if _ := reader.executable(mut vm, CodeCacheContext{parsed_source: script.parsed}) {
			assert false, 'a ${length}-byte prefix decoded'
		}
	}
}

fn test_code_cache_scalar_reads_check_unaligned_and_truncated_fields() {
	mut writer := CodeWriter{}
	writer.u8(7)
	writer.u32(0xfedcba98)
	writer.u64(0xe1d2c3b4a5968778)
	assert writer.bytes == [u8(0x07), 0x98, 0xba, 0xdc, 0xfe, 0x78, 0x87,
		0x96, 0xa5, 0xb4, 0xc3, 0xd2, 0xe1]
	mut reader := CodeReader{bytes: writer.bytes}
	assert reader.u8()! == 7
	assert reader.u32()! == 0xfedcba98
	assert reader.u64()! == 0xe1d2c3b4a5968778
	assert reader.offset == writer.bytes.len

	for length in 1 .. 5 {
		mut short := CodeReader{bytes: writer.bytes[..length], offset: 1}
		if _ := short.u32() {
			assert false, 'truncated u32 decoded'
		}
	}
	for length in 5 .. writer.bytes.len {
		mut short := CodeReader{bytes: writer.bytes[..length], offset: 5}
		if _ := short.u64() {
			assert false, 'truncated u64 decoded'
		}
	}
	mut misplaced := CodeReader{bytes: writer.bytes, offset: -1}
	if _ := misplaced.u8() {
		assert false, 'negative offset decoded'
	}
}

fn test_code_cache_utf16_writes_keep_the_little_endian_layout() {
	mut writer := CodeWriter{}
	writer.u8(7)
	writer.units(Utf16String{})
	writer.units(Utf16String.from_units([u16(0x0041), 0x0000, 0xd800, 0x0142]))
	assert writer.bytes == [u8(0x07), 0, 0, 0, 0, 4, 0, 0, 0, 0,
		0x41, 0, 0, 0, 0, 0xd8, 0x42, 0x01]
	mut reader := CodeReader{bytes: writer.bytes}
	assert reader.u8()! == 7
	assert reader.units()!.is_empty()
	assert reader.units()!.code_units() == [u16(0x0041), 0x0000, 0xd800, 0x0142]
	assert reader.offset == writer.bytes.len
}

fn test_code_cache_spans_preserve_a_borrowed_prefix_and_grow_safely() {
	mut original := [u8(42), 0, 0, 0, 0, 0, 0, 0]
	mut writer := CodeWriter{bytes: array{
		data: original.data
		len: 1
		cap: original.len
		element_size: 1
		flags: .nofree
	}}
	writer.append_span(unsafe { nil }, 0)
	assert writer.bytes.len == 1 && writer.bytes.data == original.data
	writer.string('AB')
	assert writer.bytes.data == original.data
	assert original[..7] == [u8(42), 2, 0, 0, 0, `A`, `B`]
	payload := [u8(16), 17, 18, 19]
	writer.raw(payload.data, payload.len)
	assert writer.bytes.data != original.data
	assert writer.bytes == [u8(42), 2, 0, 0, 0, `A`, `B`, 0, 16, 17, 18, 19]
	assert original == [u8(42), 2, 0, 0, 0, `A`, `B`, 0]
}
