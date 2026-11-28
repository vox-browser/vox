module libjs

// The executable and source-code records the VM and execution contexts read:
// register/local/constant layout, exception handler ranges, and the bytecode
// offset to source position map from LibJS/Bytecode/Executable.h, plus
// SourceCode/SourceRange from LibJS/SourceCode.h and SourceRange.h. Bytecode
// instructions below use V records and instruction-index offsets; they do not
// share the generated upstream interpreter's packed bytecode ABI.

@[heap]
pub struct SourceCode {
pub:
	filename Utf16String
	code     Utf16String
}

pub fn SourceCode.create(filename Utf16String, code Utf16String) &SourceCode {
	return &SourceCode{
		filename: filename
		code:     code
	}
}

// The parser owns the name SourceRange, so the runtime range is SourceCodeRange.
pub struct SourceCodeRange {
pub:
	code  ?&SourceCode
	start Position
}

pub fn (range SourceCodeRange) filename() Utf16String {
	if code := range.code {
		return code.filename
	}
	return Utf16String.new()
}

pub struct ExceptionHandlers {
pub:
	start_offset      u32
	end_offset        u32
	handler_offset    u32
	catches_exception bool
	// This instruction-index backend restores block environments by depth;
	// upstream emits SetLexicalEnvironment with a saved environment operand.
	restore_scope_depth ?u32
}

pub struct SourceMapEntry {
pub:
	bytecode_offset u32
	source_range    SourceCodeRange
}

// Compiler-generated positions all refer to the executable's source_code.
struct BytecodeSourcePosition {
	bytecode_offset u32
	start           Position
}

pub struct ClassSourceSpan {
pub:
	start u32
	end u32
}

@[heap]
pub struct Executable {
pub mut:
	name                       Utf16String
	registers_and_locals_count u32
	constants                  []Value
	identifier_table           []Utf16String
	local_variable_names       []Utf16String
	local_index_base           u32
	// Sorted by start_offset with exclusive end offsets.
	exception_handlers []ExceptionHandlers
	// Source location changes, sorted by bytecode_offset.
	source_map      []SourceMapEntry
	bytecode_length u32
	source_code     ?&SourceCode
	instructions    []Instruction
	global_bindings []GlobalBinding
	class_source_spans []ClassSourceSpan
	class_field_initializers []&JsFunctionData
	parsed_source &ParsedSource = unsafe { nil }
	starting_line u32 = 1
	// Stable role inside the owning source, used only by the disk code cache.
	native_cache_scope string
mut:
	validation_snapshot ?&ValidationSnapshot
	validation_successes u32
	compiler_validation ?CompilerValidation
	register_name_index ?&FunctionRegisterNameIndex
	regexp_literal_programs []RegExpLiteralProgram
	// Appended last: native code compiled against earlier fields keeps its offsets.
	call_plan ?&FunctionCallPlan
	property_hints []u32
	binding_hints  []u32
	// Frame slots of each instruction's operands (operand_slots.v).
	operand_slots             []OperandSlots
	operand_slot_instructions voidptr
	operand_slot_bases        [4]u32
	bytecode_source_positions []BytecodeSourcePosition
	// Parameter and var registers used by function entry. All closures using
	// this body share its layout.
	function_register_bindings []FunctionRegisterBinding
}

pub fn (executable &Executable) get_identifier(index u32) Utf16String {
	return executable.identifier_table[index]
}

pub fn (executable &Executable) exception_handlers_for_offset(offset u32) ?ExceptionHandlers {
	// NB: exception_handlers is sorted by start_offset.
	mut low := 0
	mut high := executable.exception_handlers.len
	for low < high {
		middle := low + (high - low) / 2
		entry := executable.exception_handlers[middle]
		if offset < entry.start_offset {
			high = middle
		} else if offset >= entry.end_offset {
			low = middle + 1
		} else {
			return entry
		}
	}
	return none
}

@[inline; direct_array_access]
fn (mut generator BytecodeGenerator) record_source_position(offset u32, start Position) {
	positions := generator.executable.bytecode_source_positions
	if positions.len > 0 && positions[positions.len - 1].start == start {
		return
	}
	push_compiler_output(mut generator.executable.bytecode_source_positions, BytecodeSourcePosition{
		bytecode_offset: offset
		start:           start
	}, generator.output_storage)
}

fn source_map_index_at[T](entries []T, offset u32) int {
	mut low := 0
	mut high := entries.len
	for low < high {
		middle := low + (high - low) / 2
		if entries[middle].bytecode_offset <= offset {
			low = middle + 1
		} else {
			high = middle
		}
	}
	return low - 1
}

pub fn (executable &Executable) source_range_at(offset u32) ?SourceCodeRange {
	if offset >= executable.bytecode_length {
		return none
	}
	if executable.source_map.len > 0 {
		index := source_map_index_at(executable.source_map, offset)
		if index < 0 { return none }
		return executable.source_map[index].source_range
	}
	index := source_map_index_at(executable.bytecode_source_positions, offset)
	if index < 0 { return none }
	return SourceCodeRange{
		code:  executable.source_code
		start: executable.bytecode_source_positions[index].start
	}
}

pub fn (executable &Executable) get_source_range(program_counter u32) SourceCodeRange {
	if range := executable.source_range_at(program_counter) {
		return range
	}
	return SourceCodeRange{}
}
