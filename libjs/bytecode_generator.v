module libjs

import os
import platform

// Selected paths from Rust/src/bytecode/{generator,codegen}.rs.
// The V stream uses instruction indices. Complete body statements reuse their
// temporary range; control-flow liveness allocation and packed ABI remain pending.
// Ordinary functions retain their defining source and compile on first call.
// Unsupported top-level syntax fails before the program executes.
struct BytecodeLoop {
mut:
	is_iteration bool = true
	breaks      []u32
	continues   []u32
	scope_depth int
	iterator    ?Operand
	returns     []LoopReturnExit
	abrupts     []LoopAbruptExit
}

struct BytecodeGenerator {
mut:
	// Identifier-table positions by name hash once the table is large
	// (identifier()); every identifier use looked its name up.
	identifier_positions PositionTable
	constant_operand_indices [16]u32
	string_operand_indices [16]u32
	string_operands_started bool
	undefined_operand_index u32
	register_bindings []FunctionRegisterBinding
	// Per register binding: a lexical binding's initialization has been emitted.
	lexical_initialized []bool
	rejected_lexicals   []u32
	// Register binding position per function-scope local index, or -1.
	variable_positions []int
	executable    &Executable
	output_storage platform.ThreadScratchScope
	strict        bool
	starting_line u32 = 1
	range         SourceRange
	scope_depth   int
	with_depth    int
	loops         []BytecodeLoop
	labels        []BytecodeLabel
	finalizers    []BytecodeFinally
	function_body bool
	generator_function bool
	async_generator_function bool
	// Function-table ids whose declarations were instantiated (any position).
	initialized_functions PositionTable
	// Non-lexical global_bindings names by hash, for the first entries indexed.
	var_binding_names   PositionTable
	var_binding_indexed int
	annex_b_function_names []Utf16String
	compile_stack_minimum uint
}

const compiler_stack_reserve = uint(512 * 1024)
const direct_compiler_stack_check = os.getenv('VOX_LIBJS_DIRECT_COMPILER_STACK_CHECK') != '0'

fn (mut generator BytecodeGenerator) check_compile_stack() ! {
	if generator.compile_stack_minimum == 0 {
		generator.compile_stack_minimum = StackInfo.new().base + compiler_stack_reserve
	}
	minimum := generator.compile_stack_minimum
	// Cache the address threshold for this generator. Each check still reads
	// the live frame so a deep expression cannot consume the reserved stack.
	exhausted := if direct_compiler_stack_check {
		C.vox_ak_current_frame_address() < minimum
	} else {
		(StackInfo{base: minimum - compiler_stack_reserve}).size_free() < compiler_stack_reserve
	}
	if exhausted {
		return error('LibJS bytecode compilation stack budget exceeded')
	}
}

const inline_instruction_append = os.getenv('VOX_LIBJS_INLINE_INSTRUCTION_APPEND') == '1'
const inline_bytecode_source_position = os.getenv('VOX_LIBJS_INLINE_BYTECODE_SOURCE_POSITION') != '0'

@[direct_array_access]
fn (mut generator BytecodeGenerator) emit(instruction Instruction) u32 {
	mut instructions := &generator.executable.instructions
	length := instructions.len
	index := u32(length)
	// Store the record directly in the reserved buffer in split C builds.
	if inline_instruction_append && length < instructions.cap {
		unsafe {
			mut records := &Instruction(instructions.data)
			records[length] = instruction
			instructions.len = length + 1
		}
	} else {
		push_compiler_output(mut instructions, instruction, generator.output_storage)
	}
	mut start := generator.range.start
	if start.line > 0 { start.line += generator.starting_line - 1 }
	if inline_bytecode_source_position {
		// Keep the common comparison in the emitter even when the C backend
		// splits the source-position helper into a separate compilation unit.
		mut positions := &generator.executable.bytecode_source_positions
		if positions.len > 0 {
			previous := unsafe { &(&BytecodeSourcePosition(positions.data))[positions.len - 1] }
			if previous.start.offset == start.offset && previous.start.column == start.column
				&& previous.start.line == start.line { return index }
		}
		push_compiler_output(mut positions, BytecodeSourcePosition{bytecode_offset: index, start: start},
			generator.output_storage)
	} else {
		generator.record_source_position(index, start)
	}
	return index
}

fn (mut generator BytecodeGenerator) patch(index u32) {
	generator.executable.instructions[index].target = u32(generator.executable.instructions.len)
}

fn (mut generator BytecodeGenerator) temporary() Operand {
	index := generator.executable.registers_and_locals_count
	generator.executable.registers_and_locals_count++
	return Operand.register(index)
}

const reuse_constant_operands = os.getenv('VOX_LIBJS_REUSE_CONSTANT_OPERANDS') != '0'

fn (mut generator BytecodeGenerator) constant(value Value) Operand {
	index := u32(generator.executable.constants.len)
	bits := u64(value.bits)
	// Immediate bits are stable across VMs and processes. Operand layouts
	// participate in the persistent native-code key.
	if reuse_constant_operands && (bits < value_cell_min || bits >= value_double_bias) {
		// Keep undefined separate: implicit receivers and returns use it often.
		mut cached := &generator.undefined_operand_index
		if bits != 0 {
			bucket := (bits ^ (bits >> 4) ^ (bits >> 32)) & 15
			cached = unsafe { &(&u32(&generator.constant_operand_indices[0]))[bucket] }
		}
		previous := *cached
		if previous != 0 {
			constants := unsafe { &Value(generator.executable.constants.data) }
			if unsafe { constants[previous - 1].bits } == value.bits {
				return Operand.constant(previous - 1)
			}
		}
		unsafe { *cached = index + 1 }
	}
	push_compiler_output(mut generator.executable.constants, value, generator.output_storage)
	return Operand.constant(index)
}

const identifier_index_minimum = 16
const direct_compiler_identifier_lookup = os.getenv('VOX_LIBJS_DIRECT_COMPILER_IDENTIFIER_LOOKUP') != '0'

// Whether global_bindings has a non-lexical entry named `name`. The list
// only grows, so entries are indexed once, after the first sixteen.
fn (mut generator BytecodeGenerator) has_var_binding(name Utf16String) bool {
	bindings := generator.executable.global_bindings
	if bindings.len < identifier_index_minimum {
		return bindings.any(it.name == name && !it.is_lexical)
	}
	if generator.var_binding_indexed > bindings.len {
		generator.var_binding_names.clear()
		generator.var_binding_indexed = 0
	}
	for generator.var_binding_indexed < bindings.len {
		entry := bindings[generator.var_binding_indexed]
		if !entry.is_lexical {
			mut slot := binding_lookup_hash(entry.name)
			for generator.var_binding_names.get(slot) != none { slot++ }
			generator.var_binding_names.set(slot, generator.var_binding_indexed)
		}
		generator.var_binding_indexed++
	}
	mut hash := binding_lookup_hash(name)
	for {
		position := generator.var_binding_names.get(hash) or { return false }
		if bindings[position].name == name { return true }
		hash++
	}
	return false
}

fn (mut generator BytecodeGenerator) identifier(name Utf16String) u32 {
	table := generator.executable.identifier_table
	index := u32(table.len)
	if table.len < identifier_index_minimum {
		if direct_compiler_identifier_lookup {
			// The span owns every record up to table.len. Reject different
			// lengths before passing a full string view to the comparison.
			entries := unsafe { &Utf16String(table.data) }
			for position in 0 .. table.len {
				existing := unsafe { &entries[position] }
				if existing.count == name.count && *existing == name { return u32(position) }
			}
		} else {
			for position, existing in table {
				if existing == name { return u32(position) }
			}
		}
	} else {
		if generator.identifier_positions.count != table.len {
			// The first lookup past the minimum (or after a direct table edit)
			// indexes every entry.
			if direct_compiler_identifier_lookup {
				generator.identifier_positions.reset_for_entries(table.len + 1)
			} else {
				generator.identifier_positions.clear()
			}
			for index, existing in table { generator.index_identifier(existing, index) }
		}
		mut hash := binding_lookup_hash(name)
		for {
			position := generator.identifier_positions.get(hash) or {
				// This is the first free hash after any collisions. The
				// append can use it without hashing and scanning again.
				if direct_compiler_identifier_lookup { generator.identifier_positions.set(hash, int(index)) }
				break
			}
			if table[position] == name { return u32(position) }
			hash++
		}
	}
	generator.executable.identifier_table << name.clone()
	if !direct_compiler_identifier_lookup && table.len >= identifier_index_minimum {
		generator.index_identifier(name, int(index))
	}
	return index
}

// Equal-hash names take the following free hash, as IndexedProperties does.
fn (mut generator BytecodeGenerator) index_identifier(name Utf16String, position int) {
	mut hash := binding_lookup_hash(name)
	for generator.identifier_positions.get(hash) != none { hash++ }
	generator.identifier_positions.set(hash, position)
}

fn (generator &BytecodeGenerator) unsupported(description string) IError {
	filename := (generator.executable.source_code or { panic('missing source') }).filename.str()
	return error('LibJS bytecode: ${filename}:${generator.range.start.line +
		generator.starting_line - 1}:${generator.range.start.column + 1}: ${description} is not translated yet')
}

fn binary_opcode(op BinaryOp) OpCode {
	return match op {
		.addition { .add }
		.subtraction { .sub }
		.multiplication { .mul }
		.division { .div }
		.modulo { .mod_ }
		.exponentiation { .exp }
		.strictly_equals { .strict_equals }
		.strictly_inequals { .strict_inequals }
		.loosely_equals { .loose_equals }
		.loosely_inequals { .loose_inequals }
		.less_than { .less_than }
		.less_than_equals { .less_than_equals }
		.greater_than { .greater_than }
		.greater_than_equals { .greater_than_equals }
		.bitwise_and { .bitwise_and }
		.bitwise_or { .bitwise_or }
		.bitwise_xor { .bitwise_xor }
		.left_shift { .left_shift }
		.right_shift { .right_shift }
		.unsigned_right_shift { .unsigned_right_shift }
		.in_op { .in_op }
		.instance_of { .instance_of }
	}
}

fn identifier_name(expression &Expression) !Utf16String {
	if expression.kind.tag != .identifier_expr {
		return error('Only identifier assignment targets are translated')
	}
	return (expression.kind.identifier() or { return error('Identifier is missing') }).name
}

// codegen.rs::emit_compound_assignment.
fn compound_assignment_opcode(op AssignmentOp) !OpCode {
	return match op {
		.bitwise_and_assignment { .bitwise_and }
		.bitwise_or_assignment { .bitwise_or }
		.bitwise_xor_assignment { .bitwise_xor }
		.left_shift_assignment { .left_shift }
		.right_shift_assignment { .right_shift }
		.unsigned_right_shift_assignment { .unsigned_right_shift }
		.addition_assignment { .add }
		.subtraction_assignment { .sub }
		.multiplication_assignment { .mul }
		.division_assignment { .div }
		.modulo_assignment { .mod_ }
		.exponentiation_assignment { .exp }
		else { return error('Invalid compound assignment operator') }
	}
}

// codegen.rs::{generate_member_expression,generate_call_expression}: retain the
// base before evaluating a computed key and reuse it as a method's receiver.
fn (mut generator BytecodeGenerator) member_reference(mut vm VM, expression &Expression) !(Operand, Operand) {
	return generator.member_reference_retained(mut vm, expression, true)
}

// `retained` keeps the base and key across later evaluation that may assign
// this frame's locals; otherwise the caller consumes them first.
fn (mut generator BytecodeGenerator) member_reference_retained(mut vm VM, expression &Expression, retained bool) !(Operand, Operand) {
	kind := &expression.kind
	object := kind.object() or { return error('Missing member base') }
	mut property := &Expression(unsafe { nil })
	mut name := Utf16String{}
	if kind.computed {
		property = kind.rhs() or { return error('Missing member property') }
	} else {
		name = kind.dotted_member_name() or { return error('Missing member property') }
	}
	mut base := Operand{}
	if object.kind.tag == .super_expr {
		base = generator.temporary()
		generator.emit(Instruction{op: .resolve_this_binding, dst: base})
	} else if !retained {
		base = if kind.computed { generator.value_before(mut vm, object, property)! }
			else { generator.immediate_value(mut vm, object)! }
	} else { base = generator.expression(mut vm, object)! }
	key := if kind.computed {
		if retained { generator.expression(mut vm, property)! } else { generator.immediate_value(mut vm, property)! }
	} else {
		generator.string_constant(mut vm, name, true)
	}
	if object.kind.tag == .super_expr {
		receiver := base
		base = generator.temporary()
		generator.emit(Instruction{op: .resolve_super_reference, dst: base, lhs: receiver})
	}
	return base, key
}

fn (mut generator BytecodeGenerator) short_circuit(op LogicalOp, operand Operand) []u32 {
	if op == .nullish_coalescing {
		take_rhs := generator.emit(Instruction{ op: .jump_if_nullish, lhs: operand })
		skip_rhs := generator.emit(Instruction{ op: .jump })
		generator.patch(take_rhs)
		return [skip_rhs]
	}
	return [
		generator.emit(Instruction{
			op:  if op == .and_op { OpCode.jump_if_false } else { OpCode.jump_if_true }
			lhs: operand
		}),
	]
}

// generate_assignment_expression's non-super member branches. The retained
// base and property are Values, as upstream: GetByValue and PutByValue each
// perform ToPropertyKey, without re-evaluating either AST expression.
fn (mut generator BytecodeGenerator) member_assignment(mut vm VM, target &Expression, op AssignmentOp, rhs &Expression) !Operand {
	base, key := generator.member_reference_retained(mut vm, target, might_contain_assignment(rhs))!
	dst := generator.temporary()
	mut jumps := []u32{}
	if op != .assignment {
		generator.emit(Instruction{
			op:     member_property_opcode(target, .get_property)
			dst:    dst
			lhs:    base
			rhs:    key
			strict: generator.strict
		})
		if op in [.and_assignment, .or_assignment, .nullish_assignment] {
			logical := match op {
				.and_assignment { LogicalOp.and_op }
				.or_assignment { LogicalOp.or_op }
				else { LogicalOp.nullish_coalescing }
			}

			jumps = generator.short_circuit(logical, dst)
		}
	}
	right := generator.immediate_value(mut vm, rhs)!
	if op == .assignment || jumps.len > 0 {
		generator.emit(Instruction{ op: .mov, dst: dst, lhs: right })
	} else {
		generator.emit(Instruction{
			op:  compound_assignment_opcode(op)!
			dst: dst
			lhs: dst
			rhs: right
		})
	}
	generator.emit(Instruction{
		op:     member_property_opcode(target, .put_property)
		lhs:    base
		rhs:    key
		src:    dst
		strict: generator.strict
	})
	for jump in jumps {
		generator.patch(jump)
	}
	return dst
}

fn (mut generator BytecodeGenerator) expression(mut vm VM, expression &Expression) !Operand {
	generator.check_compile_stack()!
	previous_range := generator.range
	generator.range = expression.range
	defer { generator.range = previous_range }
	// ExpressionKind is large and its accessors take references; do not copy it.
	kind := &expression.kind
	match kind.tag {
		.yield_expr { return generator.yield_expression(mut vm, expression) }
		.import_call {
			specifier := generator.expression(mut vm, kind.specifier() or { return error('Missing import specifier') })!
			options := if options_expression := kind.options() { generator.expression(mut vm, options_expression)! } else { generator.constant(js_undefined()) }
			result := generator.temporary()
			generator.emit(Instruction{op: .import_call, dst: result, lhs: specifier, rhs: options})
			return result
		}
		.tagged_template_literal { return generator.tagged_template(mut vm, expression) }
		.template_literal {
			data := kind.template_data() or { return error('Missing template literal') }
			mut text := generator.constant(Value.from_string(vm.create_string(Utf16String.new())))
			// codegen.rs::generate_template_literal: evaluate each substitution
			// and ToString it before evaluating the next one. Addition itself
			// uses the default primitive hint and cannot perform this conversion.
			// Index the AST lists: a `for x in` loop copies each 312-byte Expression.
			for part_index in 0 .. data.expressions.len {
				part := unsafe { &data.expressions[part_index] }
				value := generator.expression(mut vm, part)!
				mut segment := value
				if part.kind.tag != .string_literal {
					segment = generator.temporary()
					generator.emit(Instruction{op: .to_string, dst: segment, lhs: value})
				}
				joined := generator.temporary()
				generator.emit(Instruction{op: .add, dst: joined, lhs: text, rhs: segment})
				text = joined
			}
			return text
		}
		.class_expr { return generator.class_expression(mut vm, kind.class_data() or { return error('Missing class expression') }) }
		.meta_property {
			dst := generator.temporary()
			generator.emit(Instruction{op: if kind.meta_property_type == .import_meta { OpCode.get_import_meta } else { OpCode.get_new_target },dst:dst})
			return dst
		}
		.super_call {
			data := kind.super_call_data() or { return error('Missing super call data') }
			callee := generator.temporary()
			generator.emit(Instruction{op: .get_super_constructor, dst: callee})
			if !data.is_synthetic && data.arguments.any(it.is_spread) {
				argument_array := generator.arguments_array(mut vm, data.arguments)!
				result := generator.temporary()
				generator.emit(Instruction{op: .super_construct_with_array, dst: result, lhs: callee, rhs: argument_array})
				return result
			}
			mut argument_values := []Operand{}
			if !data.is_synthetic {
				for argument_index in 0 .. data.arguments.len {
					argument_values << generator.expression(mut vm, unsafe { &data.arguments[argument_index].value })!
				}
			}
			result := generator.temporary()
			// A default derived constructor forwards the actual argument list;
			// its synthetic spread must not consult Array's iterator.
			generator.emit(Instruction{op: .super_construct, dst: result, lhs: callee, arguments: generator.argument_list(argument_values), strict: data.is_synthetic})
			return result
		}
		.await_expr {
			value := generator.expression(mut vm, kind.operand() or { return error('Missing await operand') })!
			return generator.emit_await(value)
		}
		.regexp_literal {
			data := kind.regexp_data() or { return error('Missing regular expression') }
			engine := compile_regexp_engine(data.pattern, data.flags) or {
				return error('SyntaxError: ' + err.msg())
			}
			dst := generator.temporary()
			pattern := generator.constant(Value.from_string(vm.create_string(data.pattern)))
			flags := generator.constant(Value.from_string(vm.create_string(data.flags)))
			generator.executable.regexp_literal_programs << RegExpLiteralProgram{
				constant_index: pattern.index()
				engine: engine
			}
			generator.emit(Instruction{op: .new_regexp, dst: dst, lhs: pattern, rhs: flags})
			return dst
		}
		.array_expr {
			for element in kind.array_elements() {
				if value := element {
					if value.kind.tag == .spread { return generator.array_literal_with_spread(mut vm, kind.array_elements()) }
				}
			}
			dst := generator.temporary()
			generator.emit(Instruction{op: .new_array, dst: dst, lhs: generator.constant(Value.from_f64(f64(kind.array_elements().len)))})
			for index, element in kind.array_elements() {
				if value := element {
					item := generator.expression(mut vm, &value)!
					// Each element index is distinct, so every definition is fresh.
					generator.emit(Instruction{op: .define_property, lhs: dst, rhs: generator.constant(Value.from_f64(f64(index))), src: item, annex_b: true})
				}
			}
			return dst
		}
		.object_expr {
			return generator.object_literal(mut vm, kind.object_properties())
		}
		.function_expr {
			dst := generator.temporary()
			generator.emit(Instruction{op: .new_function, dst: dst, identifier: kind.function_id.id, strict: generator.executable.parsed_source.function_table.get(kind.function_id).name != none})
			return dst
		}
		.numeric_literal {
			return generator.constant(Value.from_f64(kind.numeric_value))
		}
		.big_int_literal {
			// codegen.rs::bigint_literal_digits and RustIntegration.cpp's BigInt
			// constant reader; SignedBigInteger::from_base removes separators.
			digits := kind.big_int_value().trim_string_right('n').replace('_', '')
			integer := string_to_bigint(utf16_string(digits)) or {
				return error('Invalid parsed BigInt literal')
			}
			return generator.constant(Value.from_bigint(integer))
		}
		.string_literal {
			return generator.string_constant(mut vm, kind.literal_string(), false)
		}
		.boolean_literal {
			return generator.constant(Value.from_bool(kind.bool_value))
		}
		.null_literal {
			return generator.constant(js_null())
		}
		.identifier_expr {
			dst := generator.temporary()
			generator.load_identifier(expression, dst)!
			return dst
		}
		.this_expr {
			dst := generator.temporary()
			generator.emit(Instruction{ op: .resolve_this_binding, dst: dst })
			return dst
		}
		.call, .new_expr {
			data := kind.call_data() or { return error('Missing call data') }
			is_new := kind.tag == .new_expr
			mut callee := Operand{}
			mut this_value := generator.constant(js_undefined())
			if is_new {
				// A new-expression evaluates its callee as a value; no method
				// receiver or environment this-binding is supplied to [[Construct]].
				callee = generator.expression(mut vm, &data.callee)!
			} else {
				callee, this_value = generator.call_reference_with_arguments(mut vm, &data.callee,
					data.arguments)!
			}
			// codegen.rs::generate_call_expression: evaluate arguments left to
			// right after retaining the callee and receiver. This generator's
			// temporaries are never reused, so later arguments cannot overwrite them.
			dst := generator.temporary()
			generator.emit_call_arguments(mut vm, dst, callee, this_value, data.arguments, is_new)!
			return dst
		}
		.optional_chain {
			value, _ := generator.optional_chain_reference(mut vm, expression, false)!
			return value
		}
		.member {
			base, key := generator.member_reference_retained(mut vm, expression, false)!
			dst := generator.temporary()
			generator.emit(Instruction{
				op:     member_property_opcode(expression, .get_property)
				dst:    dst
				lhs:    base
				rhs:    key
				strict: generator.strict
			})
			return dst
		}
		.binary {
			if kind.binary_op == .in_op {
				if lhs := kind.lhs() {
					if identifier := lhs.kind.private_identifier() {
						base := generator.expression(mut vm, kind.rhs() or { return error('Missing private in object') })!
						dst := generator.temporary()
						generator.emit(Instruction{op: .has_private, dst: dst, lhs: base, rhs: generator.constant(Value.from_string(vm.create_string(identifier.name)))})
						return dst
					}
				}
			}
			op := binary_opcode(kind.binary_op)
			rhs := kind.rhs() or { return error('Missing binary rhs') }
			left := generator.value_before(mut vm, kind.lhs() or { return error('Missing binary lhs') },
				rhs)!
			right := generator.immediate_value(mut vm, rhs)!
			dst := generator.temporary()
			generator.emit(Instruction{ op: op, dst: dst, lhs: left, rhs: right })
			return dst
		}
		.logical {
			dst := generator.temporary()
			left := generator.immediate_value(mut vm,
				kind.lhs() or { return error('Missing logical lhs') })!
			generator.emit(Instruction{ op: .mov, dst: dst, lhs: left })
			jumps := generator.short_circuit(kind.logical_op, dst)
			right := generator.immediate_value(mut vm, kind.rhs() or {
				return error('Missing logical rhs')
			})!
			generator.emit(Instruction{ op: .mov, dst: dst, lhs: right })
			for jump in jumps {
				generator.patch(jump)
			}
			return dst
		}
		.conditional {
			return generator.conditional_tail(mut vm, expression)
		}
		.sequence {
			mut last := generator.constant(js_undefined())
			parts := kind.expressions()
			for part_index in 0 .. parts.len {
				last = generator.expression(mut vm, unsafe { &parts[part_index] })!
			}
			return last
		}
		.unary {
			operand := kind.operand() or { return error('Missing unary operand') }
			dst := generator.temporary()
			if kind.unary_op == .typeof_op && operand.kind.tag == .identifier_expr {
				if local := generator.expression_register(operand) {
					generator.emit(Instruction{op: .typeof_op, dst: dst, lhs: local})
					return dst
				}
				generator.emit(Instruction{
					op:         .typeof_binding
					dst:        dst
					identifier: generator.identifier(identifier_name(operand)!)
					strict:     generator.strict
					target:     if use_typeof_binding_hints { static_binding_target(operand) } else { u32(0) }
				})
				return dst
			}
			if kind.unary_op == .delete_op {
				// codegen.rs::emit_delete_reference: identifiers are resolved
				// without GetValue; non-references run only for their side effects.
				if operand.kind.tag == .identifier_expr {
					if _ := generator.expression_register(operand) {
						generator.emit(Instruction{op: .mov, dst: dst, lhs: generator.constant(Value.from_bool(false))})
						return dst
					}
					generator.emit(Instruction{
						op:         .delete_binding
						dst:        dst
						identifier: generator.identifier(identifier_name(operand)!)
						strict:     generator.strict
					})
				} else if operand.kind.tag == .optional_chain {
					value, _ := generator.optional_chain_reference(mut vm, operand, true)!
					return value
				} else if operand.kind.tag == .member {
					base, key := generator.member_reference_retained(mut vm, operand, false)!
					generator.emit(Instruction{
						op:     member_property_opcode(operand, .delete_property)
						dst:    dst
						lhs:    base
						rhs:    key
						strict: generator.strict
					})
				} else {
					generator.expression(mut vm, operand)!
					return generator.constant(Value.from_bool(true))
				}
				return dst
			}
			value := generator.immediate_value(mut vm, operand)!
			if kind.unary_op == .void_op { return generator.constant(js_undefined()) }
			op := match kind.unary_op {
				.plus { OpCode.unary_plus }
				.minus { OpCode.unary_minus }
				.not_op { OpCode.not_op }
				.bitwise_not { OpCode.bitwise_not }
				else { OpCode.typeof_op }
			}

			generator.emit(Instruction{ op: op, dst: dst, lhs: value })
			return dst
		}
		.assignment {
			target := kind.assignment_lhs() or { return error('Missing assignment target') }
			if target is AssignmentLhsPattern {
				if kind.assignment_op != .assignment { return error('Invalid destructuring assignment operator') }
				value := generator.expression(mut vm, kind.rhs() or { return error('Missing assignment rhs') })!
				generator.assignment_pattern(mut vm, target.pattern, value)!
				return value
			}
			if target !is AssignmentLhsExpression {
				return error('Invalid assignment target')
			}
			if target.expression.kind.tag == .member {
				return generator.member_assignment(mut vm, target.expression, kind.assignment_op, kind.rhs() or {
					return error('Missing assignment rhs')
				})
			}
			identifier := target.expression.kind.identifier() or {
				return generator.unsupported('property assignment')
			}
			rhs := kind.rhs() or { return error('Missing assignment rhs') }
			reference := generator.prepare_identifier_assignment_if_needed(identifier, kind.assignment_op != .assignment)
			if kind.assignment_op == .assignment {
				right := generator.expression(mut vm, rhs)!
				// The right side's own result register already holds the value.
				value := if generator.is_expression_temporary(right) { right } else {
					dst := generator.temporary()
					generator.emit(Instruction{op: .mov, dst: dst, lhs: right})
					dst
				}
				if prepared := reference {
					generator.store_assignment_target(mut vm, prepared, value)!
				} else {
					generator.store_identifier(target.expression, value)!
				}
				return value
			}
			dst := generator.temporary()
			logical_assignment := kind.assignment_op in [.and_assignment, .or_assignment, .nullish_assignment]
			if reference == none && !logical_assignment && !might_contain_assignment(rhs) {
				if local := generator.in_place_register(target.expression) {
					right := generator.immediate_value(mut vm, rhs)!
					generator.emit(Instruction{ op: compound_assignment_opcode(kind.assignment_op)!, dst: dst, lhs: local, rhs: right })
					generator.store_identifier(target.expression, dst)!
					return dst
				}
			}
			{
				read_target := reference or { PreparedAssignmentTarget{} }
				if read_target.is_binding && read_target.binding_scope != global_binding_scope {
					generator.emit(Instruction{op: .read_binding_reference, dst: dst, lhs: read_target.binding})
				} else {
					generator.load_identifier(target.expression, dst)!
				}
				mut jumps := []u32{}
				if kind.assignment_op in [.and_assignment, .or_assignment, .nullish_assignment] {
					logical := match kind.assignment_op {
						.and_assignment { LogicalOp.and_op }
						.or_assignment { LogicalOp.or_op }
						else { LogicalOp.nullish_coalescing }
					}

					jumps = generator.short_circuit(logical, dst)
				}
				right := generator.immediate_value(mut vm, rhs)!
				if jumps.len > 0 {
					generator.emit(Instruction{ op: .mov, dst: dst, lhs: right })
				} else {
					actual := compound_assignment_opcode(kind.assignment_op)!

					generator.emit(Instruction{ op: actual, dst: dst, lhs: dst, rhs: right })
				}
				if prepared := reference {
					generator.store_assignment_target(mut vm, prepared, dst)!
				} else {
					generator.store_identifier(target.expression, dst)!
				}
				for jump in jumps {
					generator.patch(jump)
				}
				return dst
			}
		}
		.update {
			operand := kind.argument() or { return error('Missing update operand') }
			if operand.kind.tag == .member {
				// generate_update_expression: retain base/key for store-back, and
				// preserve the numeric old value for postfix results.
				base, key := generator.member_reference_retained(mut vm, operand, false)!
				old := generator.temporary()
				generator.emit(Instruction{
					op:     member_property_opcode(operand, .get_property)
					dst:    old
					lhs:    base
					rhs:    key
					strict: generator.strict
				})
				generator.emit(Instruction{ op: .to_numeric, dst: old, lhs: old })
				dst := generator.temporary()
				generator.emit(Instruction{
					op:  if kind.update_op == .increment {
						OpCode.increment
					} else {
						OpCode.decrement
					}
					dst: dst
					lhs: old
				})
				generator.emit(Instruction{
					op:     member_property_opcode(operand, .put_property)
					lhs:    base
					rhs:    key
					src:    dst
					strict: generator.strict
				})
				return if kind.prefixed { dst } else { old }
			}
			identifier := operand.kind.identifier() or { return generator.unsupported('property update') }
			reference := if identifier.is_inside_with {
				?PreparedAssignmentTarget(generator.prepare_identifier_assignment(identifier.name, 0))
			} else { none }
			old := generator.temporary()
			if prepared := reference {
				generator.emit(Instruction{op: .read_binding_reference, dst: old, lhs: prepared.binding})
				generator.emit(Instruction{op: .to_numeric, dst: old, lhs: old})
			} else if local := generator.in_place_register(operand) {
				generator.emit(Instruction{ op: .to_numeric, dst: old, lhs: local })
			} else {
				generator.load_identifier(operand, old)!
				generator.emit(Instruction{ op: .to_numeric, dst: old, lhs: old })
			}
			dst := generator.temporary()
			generator.emit(Instruction{
				op:  if kind.update_op == .increment { OpCode.increment } else { OpCode.decrement }
				dst: dst
				lhs: old
			})
			if prepared := reference {
				generator.store_assignment_target(mut vm, prepared, dst)!
			} else {
				generator.store_identifier(operand, dst)!
			}
			return if kind.prefixed { dst } else { old }
		}
		else {
			return generator.unsupported(kind.tag.str())
		}
	}
}

fn declaration_bound_names(declaration VariableDeclarator) []Utf16String {
    mut names := []Utf16String{}
    collect_declarator_names(declaration.target,mut names)
    return names
}

const direct_simple_bytecode_declarations = os.getenv('VOX_LIBJS_DIRECT_SIMPLE_BYTECODE_DECLARATIONS') != '0'

@[inline]
fn (mut generator BytecodeGenerator) declare_var_name(name Utf16String) {
	if !generator.has_var_binding(name) {
		generator.executable.global_bindings << GlobalBinding{name: name.clone()}
	}
}

fn (mut generator BytecodeGenerator) collect_vars(statement &Statement) ! {
	kind := statement.kind
	if kind.tag == .function_declaration {
		name := kind.func_name() or { return error('Missing function declaration name') }
		generator.declare_var_name(name.name)
		return
	}
	if kind.tag == .variable_declaration && kind.decl_kind == .var_kind {
		for declaration in kind.declarations() {
			target := declaration.target
			if direct_simple_bytecode_declarations && target is IdentifierVarTarget {
				generator.declare_var_name(target.identifier.name)
				continue
			}
			for name in declaration_bound_names(declaration) {
				generator.declare_var_name(name)
			}
		}
	}
	if kind.tag in [.program, .block, .function_body] {
		scope := if kind.tag == .program { (kind.program_data() or { return error('Missing program') }).scope } else { kind.scope() or {
				return error('Missing block')} }
		child_items := scope.children
		for child_index in 0 .. child_items.len {
			child := unsafe { &child_items[child_index] }
			if kind.tag == .block && child.function_declaration_for_labelled_item() != none {
				continue
			}
			generator.collect_vars(child)!
		}
		if kind.tag in [.program, .function_body] && !generator.strict {
			generator.annex_b_function_names = scope.annexb_function_names.clone()
			for name in scope.annexb_function_names {
				if !generator.has_var_binding(name) {
					generator.executable.global_bindings << GlobalBinding{name: name.clone(), is_annex_b: true}
				}
			}
		}
	} else if kind.tag in [.if_stmt, .while_stmt, .do_while, .for_stmt, .for_in_of, .with_stmt] {
		if body := kind.body() { generator.collect_vars(body)! }
		if alternate := kind.alternate() { generator.collect_vars(alternate)! }
		if init := kind.for_init() {
			if init is ForInitDeclaration { generator.collect_vars(init.statement)! }
		}
		if lhs := kind.for_in_of_lhs() {
			if lhs is ForInOfLhsDeclaration { generator.collect_vars(lhs.statement)! }
		}
	} else if kind.tag == .switch_stmt {
		data := kind.switch_data() or { return error('Missing switch statement') }
		for clause in data.cases {
			child_items := clause.scope.children
			for child_index in 0 .. child_items.len {
				child := unsafe { &child_items[child_index] }
				if child.function_declaration_for_labelled_item() == none { generator.collect_vars(child)! }
			}
		}
	} else if kind.tag==.try_stmt {
		data := kind.try_data() or { return error('Missing try statement') }
		generator.collect_vars(&data.block)!
		if handler := data.handler { generator.collect_vars(&handler.body)! }
		if finalizer := data.finalizer { generator.collect_vars(&finalizer)! }
	} else if kind.tag == .labelled {
		generator.collect_vars(kind.labelled_item() or { return error('Missing labelled statement') })!
	}
}

@[inline]
fn (mut generator BytecodeGenerator) declare_local_lexical(identifier &Identifier, constant bool) {
	if generator.lexical_register_position(identifier) != none { return }
	generator.emit(Instruction{
		op: if constant { OpCode.create_immutable_binding } else { OpCode.create_mutable_binding }
		identifier: generator.identifier(identifier.name)
	})
}

fn (mut generator BytecodeGenerator) lexical_declarations(children []Statement, global bool) ! {
	child_items := children
	for child_index in 0 .. child_items.len {
		child := unsafe { &child_items[child_index] }
		if child.kind.tag == .class_declaration {
			data := child.kind.class_data() or { return error('Missing class declaration') }
			name := data.name or { return error('Missing class name') }
			if global { generator.executable.global_bindings << GlobalBinding{ name: name.name.clone(), is_lexical: true } }
			else { generator.emit(Instruction{ op: .create_mutable_binding, identifier: generator.identifier(name.name) }) }
			continue
		}
		if child.kind.tag != .variable_declaration || child.kind.decl_kind == .var_kind { continue }
		constant := child.kind.decl_kind == .const_kind
		for declaration in child.kind.declarations() {
			target := declaration.target
			if direct_simple_bytecode_declarations && target is IdentifierVarTarget {
				if global {
					generator.executable.global_bindings << GlobalBinding{name: target.identifier.name.clone(), is_lexical: true, is_constant: constant}
				} else {
					generator.declare_local_lexical(target.identifier, constant)
				}
				continue
			}
			if global {
				for name in declaration_bound_names(declaration) {
					generator.executable.global_bindings << GlobalBinding{name: name.clone(), is_lexical: true, is_constant: constant}
				}
				continue
			}
			mut identifiers := []&Identifier{}
			collect_declarator_identifiers(target, mut identifiers)
			for identifier in identifiers {
				generator.declare_local_lexical(identifier, constant)
			}
		}
	}
}

// A function body never writes the accumulator, so its completion reads as
// undefined; scripts and eval code still propagate statement completions.
fn (mut generator BytecodeGenerator) completion_value() Operand {
	if generator.drops_completions() { return generator.constant(js_undefined()) }
	return Operand.register(register_accumulator)
}

fn (mut generator BytecodeGenerator) clear_completion() {
	if generator.drops_completions() { return }
	undefined := generator.constant(js_undefined())
	generator.emit(Instruction{
		op:  .mov
		dst: Operand.register(register_accumulator)
		lhs: undefined
	})
}

fn (mut generator BytecodeGenerator) initialize_functions(children []Statement) {
	// Hoisting keeps the last declaration of each name. Record every function
	// as initialized so skipped declarations remain no-ops in the body.
	mut last_declaration := map[string]int{}
	child_items := children
	for child_index in 0 .. child_items.len {
		child := unsafe { &child_items[child_index] }
		declaration := child.function_declaration_for_labelled_item() or { continue }
		generator.initialized_functions.set(u64(declaration.kind.function_id.id), 0)
		name := declaration.kind.func_name() or { continue }
		last_declaration[name.name.str()] = child_index
	}
	if last_declaration.len == 0 { return }

	// Emit the surviving declarations in source order, matching scope metadata.
	for child_index in 0 .. child_items.len {
		child := unsafe { &child_items[child_index] }
		declaration := child.function_declaration_for_labelled_item() or { continue }
		name := declaration.kind.func_name() or { continue }
		if last_declaration[name.name.str()] != child_index { continue }
		dst := generator.temporary()
		generator.emit(Instruction{op: .new_function, dst: dst, identifier: declaration.kind.function_id.id})
		generator.emit(Instruction{op: .set_variable, lhs: dst, identifier: generator.identifier(name.name), strict: generator.strict})
	}
}

fn (mut generator BytecodeGenerator) statement(mut vm VM, statement &Statement) ! {
	generator.check_compile_stack()!
	previous_range := generator.range
	generator.range = statement.range
	defer { generator.range = previous_range }
	kind := statement.kind
	match kind.tag {
		.class_declaration {
			data := kind.class_data() or { return error('Missing class declaration') }
			name := data.name or { return error('Missing class name') }
			value := generator.class_expression(mut vm, data)!
			generator.emit(Instruction{ op: .initialize_binding, lhs: value, identifier: generator.identifier(name.name), strict: true })
		}
		.for_in_of { generator.for_in_statement(mut vm, statement)! }
		.switch_stmt { generator.switch_statement(mut vm, statement)! }
		.try_stmt { generator.try_catch_statement(mut vm,statement)! }
		.labelled { generator.labelled_statement(mut vm, statement)! }
		.with_stmt {
			object := generator.immediate_value(mut vm, kind.expression() or { return error('Missing with object') })!
			generator.emit(Instruction{op: .enter_object_scope, lhs: object})
			generator.scope_depth++
			generator.with_depth++
			generator.clear_completion()
			generator.statement(mut vm, kind.body() or { return error('Missing with body') })!
			generator.with_depth--
			generator.scope_depth--
			generator.emit(Instruction{op: .leave_scope})
		}
		.function_declaration {
			if generator.initialized_functions.get(u64(kind.function_id.id)) == none {
				return generator.unsupported('conditional function declarations')
			}
			if kind.is_hoisted && !generator.strict {
				generator.copy_annex_b_function(statement)!
			}
		}
		.return_stmt {
			if !generator.function_body { return generator.unsupported('return outside function') }
			value := if argument := kind.return_arg() {
				operand := generator.immediate_value(mut vm, argument)!
				if generator.async_generator_function { generator.emit_await(operand) } else { operand }
			} else { generator.constant(js_undefined()) }
			generator.emit_return(value)
		}
		.empty, .debugger_stmt {}
		.expression_stmt {
			expression := kind.expression() or { return error('Missing expression') }
			// A function's completion value is unobservable; its End names
			// undefined or a returned operand, never the accumulator.
			if generator.drops_completions() {
				generator.discarded_expression(mut vm, expression)!
			} else {
				value := generator.expression(mut vm, expression)!
				generator.emit(Instruction{
					op:  .mov
					dst: Operand.register(register_accumulator)
					lhs: value
				})
			}
		}
		.block {
			scope := kind.scope() or { return error('Missing block scope') }
			if generator.elide_empty_block(scope) {
				// Keep budgeted boundary operations, without allocating an empty
				// environment or changing the actual lexical-depth metadata.
				generator.emit(Instruction{op: .nop})
				child_items := scope.children
				for child_index in 0 .. child_items.len {
					child := unsafe { &child_items[child_index] }
					generator.statement(mut vm, child)!
				}
				generator.emit(Instruction{op: .nop})
				return
			}
			generator.emit(Instruction{ op: .enter_scope })
			generator.scope_depth++
			generator.lexical_declarations(scope.children, false)!
			generator.initialize_lexical_functions(scope.children)!
			child_items := scope.children
			for child_index in 0 .. child_items.len {
				child := unsafe { &child_items[child_index] }
				generator.statement(mut vm, child)!
			}
			generator.scope_depth--
			generator.emit(Instruction{ op: .leave_scope })
		}
        .variable_declaration {
            for declaration in kind.declarations() {
                if declaration.init==none && kind.decl_kind==.var_kind { continue }
				if kind.decl_kind == .var_kind && declaration.target is IdentifierVarTarget {
					// A var initializer inside with retains the existing dynamic lookup path.
					reference := if generator.with_depth > 0 {
						?PreparedAssignmentTarget(generator.prepare_identifier_assignment(declaration.target.identifier.name, 0))
					} else {
						generator.prepare_identifier_assignment_if_needed(declaration.target.identifier, false)
					}
					if target := reference {
						init := declaration.init or { return error('Missing var initializer') }
						value := generator.immediate_value(mut vm, init)!
						generator.store_assignment_target(mut vm, target, value)!
						continue
					}
				}
                value := if init := declaration.init {
                    if declaration.target is IdentifierVarTarget { generator.immediate_value(mut vm, init)! } else { generator.expression(mut vm, init)! }
                } else { generator.constant(js_undefined()) }
                generator.initialize_declaration_target(mut vm,declaration.target,value,kind.decl_kind!=.var_kind)!
            }
        }
		.if_stmt {
			generator.clear_completion()
			test := generator.immediate_value(mut vm, kind.expression() or { return error('Missing if test') })!
			alternate := generator.emit(Instruction{ op: .jump_if_false, lhs: test })
			generator.statement(mut vm,
				kind.consequent() or { return error('Missing if consequent') })!
			end := generator.emit(Instruction{ op: .jump })
			generator.patch(alternate)
			if other := kind.alternate() { generator.statement(mut vm, other)! }
			generator.patch(end)
		}
		.while_stmt, .do_while, .for_stmt {
			generator.clear_completion()
			mut for_scope := false
			mut per_iteration := []Utf16String{}
			if init := kind.for_init() {
				if init is ForInitDeclaration {
					// Register bindings need neither the loop environment nor
					// per-iteration copies: no closure can capture them.
					if init.statement.kind.decl_kind != .var_kind
						&& !generator.declaration_in_registers(init.statement) {
						for_scope = true
						generator.emit(Instruction{ op: .enter_scope })
						generator.scope_depth++
						generator.lexical_declarations([*init.statement], false)!
						if init.statement.kind.decl_kind == .let_kind {
							for declaration in init.statement.kind.declarations() {
								mut identifiers := []&Identifier{}
								collect_declarator_identifiers(declaration.target, mut identifiers)
								for identifier in identifiers {
									if generator.lexical_register_position(identifier) == none { per_iteration << identifier.name }
								}
							}
						}
					}
					generator.statement(mut vm, init.statement)!
				} else if init is ForInitExpression {
					generator.expression(mut vm, init.expression)!
				}
			}
			generator.copy_for_iteration_bindings(per_iteration)
			start := u32(generator.executable.instructions.len)
			mut exit_jump := ?u32(none)
			if kind.tag != .do_while {
				if test := kind.expression() {
					value := generator.immediate_value(mut vm, test)!
					exit_jump = generator.emit(Instruction{ op: .jump_if_false, lhs: value })
				}
			}
			generator.loops << BytecodeLoop{
				scope_depth: generator.scope_depth
			}
			generator.statement(mut vm, kind.body() or { return error('Missing loop body') })!
			continue_target := u32(generator.executable.instructions.len)
			generator.copy_for_iteration_bindings(per_iteration)
			if update := kind.update() { generator.discarded_expression(mut vm, update)! }
			if kind.tag == .do_while {
				value := generator.immediate_value(mut vm, kind.expression() or {
					return error('Missing do-while test')
				})!
				generator.emit(Instruction{ op: .jump_if_true, lhs: value, target: start })
			} else {
				generator.emit(Instruction{ op: .jump, target: start })
			}
			loop := generator.loops.pop()
			if jump := exit_jump { generator.patch(jump) }
			for jump in loop.breaks {
				generator.patch(jump)
			}
			for jump in loop.continues {
				generator.executable.instructions[jump].target = continue_target
			}
			if for_scope {
				generator.scope_depth--
				generator.emit(Instruction{ op: .leave_scope })
			}
		}
		.break_stmt, .continue_stmt {
			generator.loop_control_statement(statement)!
		}
		.throw_stmt {
			value := generator.immediate_value(mut vm, kind.throw_expr() or {
				return error('Missing throw value')
			})!
			generator.emit(Instruction{ op: .throw_op, lhs: value })
		}
		else {
			return generator.unsupported(kind.tag.str())
		}
	}
}

pub fn (mut script Script) compile(mut vm VM) !&Executable {
	if script.starting_line == 0 { return error('Script starting line must be positive') }
	if script.parsed == unsafe { nil } {
		return error('Script source is owned by an external JavaScript backend; no translated AST is available')
	}
	if cached := script.cached_executable { return cached }
	script.parsed.ensure_syntax()!
	vm.note_syntax_use(script.parsed)
	if script.parsed.has_errors() { return ScriptParseError{
			diagnostics: script.parsed.diagnostics
		} }
	program := script.parsed.program.kind.program_data() or { return error('Missing program') }
	if program.program_type == .module {
		return error('LibJS module execution is not translated yet')
	}
	filename := utf16_string(script.filename)
	mut generator := BytecodeGenerator{
		executable:    &Executable{
			name:                       filename
			registers_and_locals_count: reserved_register_count
			source_code:                script.parsed.executable_source(filename)
			parsed_source: script.parsed
			starting_line: script.starting_line
			native_cache_scope: 'script'
		}
		strict:        script.is_strict_mode
		starting_line: script.starting_line
		range:         script.parsed.program.range
	}
	generator.begin_compiler_output()
	defer { generator.output_storage.finish() }
	generator.collect_vars(&script.parsed.program)!
	generator.lexical_declarations(program.scope.children, true)!
	generator.clear_completion()
	generator.initialize_functions(program.scope.children)
	generator.body_statements(mut vm, program.scope.children)!
	generator.emit(Instruction{ op: .end, lhs: Operand.register(register_accumulator) })
	generator.executable.bytecode_length = u32(generator.executable.instructions.len)
	generator.publish_compiler_output()
	generator.executable.validate(0)!
	vm.remember_compiler_validation(generator.executable)
	script.cached_executable = generator.executable
	return generator.executable
}
