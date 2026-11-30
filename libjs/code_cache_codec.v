// SPDX-License-Identifier: BSD-2-Clause
module libjs

import math
import math.big

// Binary form of compiled LibJS code for the persistent code cache
// (code_cache.v): executables and the released function records they
// create, so a later visit can run a source's compiled code without parsing
// it. Every read is bounds-checked; a loaded executable is also validated
// before it runs.

struct CodeWriter {
mut:
	bytes []u8
}

fn (mut w CodeWriter) u8(value u8) {
	w.bytes << value
}

fn (mut w CodeWriter) bool(value bool) {
	w.bytes << u8(if value { 1 } else { 0 })
}

fn (mut w CodeWriter) u32(value u32) {
	w.bytes << u8(value)
	w.bytes << u8(value >> 8)
	w.bytes << u8(value >> 16)
	w.bytes << u8(value >> 24)
}

fn (mut w CodeWriter) u64(value u64) {
	w.u32(u32(value))
	w.u32(u32(value >> 32))
}

fn (mut w CodeWriter) i64(value i64) {
	w.u64(u64(value))
}

fn (mut w CodeWriter) units(text Utf16String) {
	units := text.as_slice()
	w.u32(u32(units.len))
	// Aligned, so that a reader can view the units in a mapped file.
	if units.len > 0 { w.align() }
	for unit in units {
		w.bytes << u8(unit)
		w.bytes << u8(unit >> 8)
	}
}

fn (mut w CodeWriter) align() {
	if w.bytes.len & 1 == 1 { w.bytes << u8(0) }
}

fn (mut w CodeWriter) string(text string) {
	w.u32(u32(text.len))
	unsafe { w.bytes.push_many(text.str, text.len) }
}

fn (mut w CodeWriter) position(position Position) {
	w.u32(position.line)
	w.u32(position.column)
	w.u32(position.offset)
}

struct CodeReader {
	bytes []u8
	// `bytes` outlive everything read from them, so names can be views of
	// them. Otherwise names are copies.
	views bool
mut:
	offset int
}

fn (mut r CodeReader) need(count int) ! {
	if count < 0 || r.offset + count > r.bytes.len { return error('truncated LibJS code cache record') }
}

fn (mut r CodeReader) u8() !u8 {
	r.need(1)!
	value := r.bytes[r.offset]
	r.offset++
	return value
}

fn (mut r CodeReader) bool() !bool {
	value := r.u8()!
	if value > 1 { return error('invalid LibJS code cache flag') }
	return value == 1
}

fn (mut r CodeReader) u32() !u32 {
	r.need(4)!
	b := r.bytes
	o := r.offset
	r.offset += 4
	return u32(b[o]) | (u32(b[o + 1]) << 8) | (u32(b[o + 2]) << 16) | (u32(b[o + 3]) << 24)
}

fn (mut r CodeReader) u64() !u64 {
	low := r.u32()!
	high := r.u32()!
	return u64(low) | (u64(high) << 32)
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
	count := r.count(2)!
	if count == 0 { return Utf16String{} }
	r.align()!
	r.need(count * 2)!
	if r.views && u64(voidptr(r.bytes.data)) & 1 == 0 {
		$if little_endian {
			view := Utf16String{units: unsafe { &u16(voidptr(&u8(r.bytes.data) + r.offset)) }, count: count}
			r.offset += count * 2
			return view
		}
	}
	mut units := []u16{len: count}
	for index in 0 .. count {
		units[index] = u16(r.bytes[r.offset]) | (u16(r.bytes[r.offset + 1]) << 8)
		r.offset += 2
	}
	return Utf16String.from_units(units)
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

fn (mut r CodeReader) position() !Position {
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

fn (mut w CodeWriter) value(value Value) ! {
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
		integer := value.as_bigint().big_integer
		bytes, _ := integer.bytes()
		w.u8(code_value_bigint)
		w.u8(u8(integer.signum + 1))
		w.u32(u32(bytes.len))
		for byte in bytes { w.u8(byte) }
	} else {
		return error('LibJS code cache cannot store this constant')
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
		code_value_string { Value.from_string(vm.create_string(r.units()!)) }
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

// `synthesized` maps a class field initializer record to its index in the
// source's synthesized records.
fn (mut w CodeWriter) executable(executable &Executable, synthesized map[voidptr]int) ! {
	w.units(executable.name)
	w.u32(executable.registers_and_locals_count)
	w.u32(u32(executable.constants.len))
	for constant in executable.constants { w.value(constant)! }
	w.u32(u32(executable.identifier_table.len))
	for name in executable.identifier_table { w.units(name) }
	w.u32(u32(executable.local_variable_names.len))
	for name in executable.local_variable_names { w.units(name) }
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
	w.u32(u32(executable.instructions.len))
	for instruction in executable.instructions {
		w.u8(u8(int(instruction.op)))
		w.u32(instruction.dst.raw)
		w.u32(instruction.lhs.raw)
		w.u32(instruction.rhs.raw)
		w.u32(instruction.src.raw)
		w.u32(instruction.identifier)
		w.u32(instruction.target)
		w.bool(instruction.strict)
		w.bool(instruction.annex_b)
		operands := instruction.arguments.as_slice()
		w.u32(u32(operands.len))
		for operand in operands { w.u32(operand.raw) }
	}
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
		index := synthesized[voidptr(record)] or { return error('LibJS code cache: unregistered class field initializer') }
		w.u32(u32(index))
	}
	w.u32(executable.starting_line)
	w.string(executable.native_cache_scope)
	w.u32(u32(executable.bytecode_source_positions.len))
	for position in executable.bytecode_source_positions {
		w.u32(position.bytecode_offset)
		w.position(position.start)
	}
	w.u32(u32(executable.function_register_bindings.len))
	for binding in executable.function_register_bindings {
		w.units(binding.name)
		w.u32(binding.slot)
		w.i64(binding.local_type)
		w.u32(binding.local_index)
		w.i64(binding.parameter_index)
		w.bool(binding.lexical)
		w.bool(binding.constant)
	}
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
	mut instructions := []Instruction{cap: r.count(31)!}
	for _ in 0 .. instructions.cap {
		op := r.u8()!
		if int(op) >= opcode_count { return error('invalid LibJS code cache opcode') }
		dst := Operand{raw: r.u32()!}
		lhs := Operand{raw: r.u32()!}
		rhs := Operand{raw: r.u32()!}
		src := Operand{raw: r.u32()!}
		identifier := r.u32()!
		target := r.u32()!
		strict := r.bool()!
		annex_b := r.bool()!
		mut operands := []Operand{len: r.count(4)!}
		for index in 0 .. operands.len { operands[index] = Operand{raw: r.u32()!} }
		instructions << Instruction{op: unsafe { OpCode(int(op)) }, dst: dst, lhs: lhs, rhs: rhs, src: src,
			identifier: identifier, target: target, strict: strict, annex_b: annex_b,
			arguments: InstructionArguments.from_array(operands)}
	}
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
	mut positions := []BytecodeSourcePosition{cap: r.count(16)!}
	for _ in 0 .. positions.cap { positions << BytecodeSourcePosition{bytecode_offset: r.u32()!, start: r.position()!} }
	mut bindings := []FunctionRegisterBinding{cap: r.count(30)!}
	for _ in 0 .. bindings.cap {
		bindings << FunctionRegisterBinding{name: r.units()!, slot: r.u32()!, local_type: int(r.i64()!),
			local_index: r.u32()!, parameter_index: int(r.i64()!), lexical: r.bool()!, constant: r.bool()!}
	}
	return &Executable{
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
	}
}

fn (mut w CodeWriter) identifier(identifier &Identifier) {
	w.units(*identifier.name)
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
	w.u32(u32(data.parameters.len))
	for parameter in data.parameters {
		binding := parameter.binding
		if binding !is IdentifierBinding { return error('LibJS code cache: unreleased parameter') }
		w.identifier((binding as IdentifierBinding).identifier)
		w.bool(parameter.is_rest)
	}
	w.i64(data.function_length)
	w.u8(u8(int(data.kind)))
	w.bool(data.is_strict_mode)
	w.bool(data.is_arrow_function)
	insights := data.parsing_insights
	w.bool(insights.uses_this)
	w.bool(insights.uses_this_from_environment)
	w.bool(insights.contains_direct_call_to_eval)
	w.bool(insights.might_need_arguments_object)
	w.bool(data.released_simple_parameters)
	w.bool(data.released_needs_arguments)
	w.bool(data.released_field_initializer)
	w.u32(u32(data.released_bound_names.len))
	for name in data.released_bound_names { w.units(name) }
}

fn (mut r CodeReader) function_record() !&JsFunctionData {
	name := if r.bool()! { ?&Identifier(r.identifier()!) } else { ?&Identifier(none) }
	start := r.u32()!
	end := r.u32()!
	mut parameters := []FunctionParameter{cap: r.count(23)!}
	for _ in 0 .. parameters.cap {
		identifier := r.identifier()!
		parameters << FunctionParameter{binding: IdentifierBinding{identifier: identifier}, is_rest: r.bool()!}
	}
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
	}
}
