module libjs

import os
import platform

const recheck_register_parameter_names = os.getenv('VOX_LIBJS_RECHECK_REGISTER_PARAMETER_NAMES') == '1'
const direct_compiler_parameter_lookup = os.getenv('VOX_LIBJS_DIRECT_COMPILER_PARAMETER_LOOKUP') != '0'
const index_function_var_names = os.getenv('VOX_LIBJS_INDEX_FUNCTION_VAR_NAMES') != '0'
const function_var_index_minimum = 16
// VOX_LIBJS_ARGUMENTS_VAR_REGISTERS=0 keeps the vars of functions with an
// observable arguments object in their environment.
const arguments_var_registers = os.getenv('VOX_LIBJS_ARGUMENTS_VAR_REGISTERS') != '0'

// Parser scope analysis marks uncaptured bindings that cannot be observed by
// eval or with. Complex parameter lists stay on their existing environment
// path; lexical_registers.v describes the let/const bindings. local_operands.v
// reads a local in place unless later argument/RHS evaluation might assign it.
struct FunctionRegisterBinding {
	name            Utf16String
	slot            u32
	local_type      int
	local_index     u32
	parameter_index int = -1
	lexical         bool
	constant        bool
}

$if test {
	__global register_bindings_disabled_for_test bool
	__global register_bindings_legacy_scope_for_test bool
	__global arguments_var_registers_disabled_for_test bool
	pub fn set_arguments_var_registers_for_testing(enabled bool) {
		arguments_var_registers_disabled_for_test = !enabled
	}
	pub fn set_register_bindings_for_testing(enabled bool) {
		register_bindings_disabled_for_test = !enabled
	}
	// Restore the earlier scope (no arrows, no nested declarations) for A/B checks.
	pub fn set_register_bindings_legacy_scope_for_testing(enabled bool) {
		register_bindings_legacy_scope_for_test = enabled
	}
	fn has_hoisted_function_names(function &ECMAScriptFunction) bool {
		scope := function.data.body.kind.scope() or { return false }
		data := scope.function_scope_data or { return false }
		return data.functions_to_initialize.len > 0 || scope.annexb_function_names.len > 0
	}
}

@[inline]
fn arguments_var_registers_disabled_for_testing() bool {
	$if test { return arguments_var_registers_disabled_for_test }
	return false
}

fn (function &ECMAScriptFunction) prepare_register_bindings(mut generator BytecodeGenerator, exclusions LexicalRegisterExclusions) {
	$if test {
		if register_bindings_disabled_for_test { return }
	}
	// An async function's await copies its whole initialized frame, local slots
	// included. A generator's first suspension precedes frame initialization,
	// whose copy drops local slots, so generators keep environment bindings.
	if function.source.parsed_source == unsafe { nil } || function.data.kind !in [.normal, .async_kind] {
		return
	}
	$if test {
		if register_bindings_legacy_scope_for_test && (function.data.is_arrow_function
			|| has_hoisted_function_names(function)) {
			return
		}
	}
	scope := function.data.body.kind.scope() or { return }
	// Complex parameter lists keep parameters and vars in the environment;
	// the body's own let/const bindings can still be slots. An observable
	// arguments object maps or copies the parameters from the environment, so
	// only its vars move to registers, as upstream LibJS does.
	if function.data.simple_parameters() {
		if function.arguments_are_unobservable(scope) {
			function.prepare_parameter_and_var_registers(scope, mut generator.register_bindings, true)
		} else if arguments_var_registers && !arguments_var_registers_disabled_for_testing() {
			function.prepare_parameter_and_var_registers(scope, mut generator.register_bindings, false)
		}
	}
	call_binding_count := generator.register_bindings.len
	generator.add_lexical_registers(&function.data.body, scope, exclusions)
	if generator.register_bindings.len == 0 { return }
	// The binding list is complete. The call plan needs only the parameter
	// and var prefix; lexical bindings are initialized by the body.
	if call_binding_count > 0 {
		generator.executable.function_register_bindings = if call_binding_count == generator.register_bindings.len {
			generator.register_bindings
		} else {
			generator.register_bindings[..call_binding_count]
		}
	}
	generator.lexical_initialized = []bool{len: generator.register_bindings.len}
	generator.variable_positions = []int{len: scope.local_variables.len, init: -1}
	for position, binding in generator.register_bindings {
		if binding.local_type == 2 && binding.local_index < u32(scope.local_variables.len) {
			generator.variable_positions[binding.local_index] = position
		}
	}
	generator.executable.local_index_base = reserved_register_count
	for binding in generator.register_bindings {
		generator.executable.local_variable_names << binding.name
	}
	generator.executable.registers_and_locals_count += u32(generator.register_bindings.len)
}

fn (function &ECMAScriptFunction) prepare_parameter_and_var_registers(scope &ScopeData, mut bindings []FunctionRegisterBinding, with_parameters bool) {
	data := scope.function_scope_data or { return }
	// Arrow functions and functions with nested declarations keep their
	// uncaptured parameters and vars in registers, as upstream LibJS does. A
	// hoisted function declaration (or Annex B block function) shares its name's
	// environment binding, so that name stays in the environment.
	mut hoisted := []Utf16String{}
	for function_to_initialize in data.functions_to_initialize {
		if function_to_initialize.child_index < 0 || function_to_initialize.child_index >= scope.children.len { return }
		declaration := scope.children[function_to_initialize.child_index]
		name := declaration.kind.func_name() or { return }
		hoisted << name.name
	}
	for name in scope.annexb_function_names { hoisted << name }
	// Duplicate parameter names share a binding. Keep their ordered
	// overwrites in the environment even when the arguments object is unused.
	if recheck_register_parameter_names {
		mut names := []Utf16String{}
		for parameter in function.data.parameters {
			if parameter.binding is IdentifierBinding {
				name := parameter.binding.identifier.name
				if names.any(it == name) { return }
				names << name
			}
		}
	} else if data.has_duplicate_parameters {
		return
	}
	for index, parameter in function.data.parameters {
		if !with_parameters {
			// Environment parameters and the arguments binding keep their
			// names; a var spelled the same way shares that binding.
			if parameter.binding is IdentifierBinding { hoisted << parameter.binding.identifier.name }
			continue
		}
		if parameter.binding is IdentifierBinding {
			identifier := parameter.binding.identifier
			if identifier.local_type != 1 || identifier.is_inside_scope_with_eval { continue }
			if hoisted.any(it == identifier.name) { continue }
			bindings << FunctionRegisterBinding{
				name:            identifier.name
				slot:            u32(bindings.len)
				local_type:      1
				local_index:     identifier.local_index
				parameter_index: index
			}
		}
	}
	if !with_parameters { hoisted << arguments_binding_name }
	mut var_names := PositionTable{}
	mut scratch := platform.ThreadScratchScope{}
	if index_function_var_names && data.vars_to_initialize.len >= function_var_index_minimum
		&& scope.local_variables.len >= function_var_index_minimum {
		mut candidates := 0
		for variable in scope.local_variables { if variable.kind == .var_kind { candidates++ } }
		if candidates >= function_var_index_minimum {
			scratch = platform.begin_thread_scratch('LibJS function var name index')
			var_names = function_var_name_index(data.vars_to_initialize)
			scratch.leave()
			if report_syntax_release { eprintln('LibJS compiler: indexed function var names for ${candidates} locals') }
		}
	}
	defer { if var_names.keys.len > 0 { scratch.finish() } }
	for index in 0 .. scope.local_variables.len {
		variable := unsafe { &scope.local_variables[index] }
		if variable.kind != .var_kind { continue }
		// A var initialization must name a function-scope declaration, rather
		// than a nested lexical/catch binding with the same spelling.
		if !is_function_var_name(data.vars_to_initialize, var_names, &variable.name) {
			continue
		}
		if hoisted.any(it == variable.name) { continue }
		bindings << FunctionRegisterBinding{
			name:        variable.name
			slot:        u32(bindings.len)
			local_type:  2
			local_index: u32(index)
		}
	}
}

fn function_var_name_index(declarations []VarToInit) PositionTable {
	mut names := PositionTable{}
	names.reset_for_entries(declarations.len)
	for index, declaration in declarations {
		if !declaration.is_function_name {
			names.set(utf16_lookup_hash(declaration.name), index)
		}
	}
	return names
}

@[inline]
fn is_function_var_name(declarations []VarToInit, names &PositionTable, name &Utf16String) bool {
	if !index_function_var_names {
		return declarations.any(it.name == *name && !it.is_function_name)
	}
	if names.count > 0 {
		index := names.get(utf16_lookup_hash(*name)) or { return false }
		if declarations[index].name == *name { return true }
		// The index stores only one declaration per hash. With a collision,
		// resolve membership by comparing the original names.
	}
	items := unsafe { &VarToInit(declarations.data) }
	for index in 0 .. declarations.len {
		item := unsafe { &items[index] }
		if !item.is_function_name && item.name == *name { return true }
	}
	return false
}

fn (executable &Executable) parameter_in_register(index int) bool {
	return executable.function_register_bindings.any(it.parameter_index == index)
}

fn (executable &Executable) variable_in_register(name Utf16String) bool {
	if use_register_call_metadata() {
		if found := executable.indexed_register_name(name) { return found }
	}
	return executable.function_register_bindings.any(it.name == name)
}

fn (generator &BytecodeGenerator) variable_register(name Utf16String) ?Operand {
	for binding in generator.register_bindings {
		if binding.name == name && !binding.lexical { return Operand.local(binding.slot) }
	}
	return none
}

fn (mut generator BytecodeGenerator) identifier_register(identifier &Identifier) ?Operand {
	return generator.identifier_register_access(identifier, false)
}

// A lexical register read or written before its initialization, or a const
// assignment, rejects the binding; compile() then compiles the function again.
fn (mut generator BytecodeGenerator) identifier_register_access(identifier &Identifier, write bool) ?Operand {
	position := generator.identifier_register_position(identifier) or { return none }
	binding := generator.register_bindings[position]
	if binding.lexical && (!generator.lexical_initialized[position] || (write && binding.constant))
		&& binding.local_index !in generator.rejected_lexicals {
		generator.rejected_lexicals << binding.local_index
	}
	return Operand.local(binding.slot)
}

fn (generator &BytecodeGenerator) identifier_register_position(identifier &Identifier) ?int {
	if identifier.is_inside_scope_with_eval { return none }
	if identifier.local_type == 2 {
		if identifier.local_index >= u32(generator.variable_positions.len) { return none }
		position := generator.variable_positions[identifier.local_index]
		if position < 0 || generator.register_bindings[position].name != identifier.name { return none }
		return position
	}
	if direct_compiler_parameter_lookup {
		if identifier.local_type == 0 { return none }
		if identifier.local_type == 1 {
			return generator.parameter_register_position(identifier)
		}
	}
	for position, binding in generator.register_bindings {
		if identifier.local_type == binding.local_type && identifier.local_index == binding.local_index
			&& identifier.name == binding.name {
			return position
		}
	}
	return none
}

fn (generator &BytecodeGenerator) parameter_register_position(identifier &Identifier) ?int {
	bindings := generator.register_bindings
	items := unsafe { &FunctionRegisterBinding(bindings.data) }
	index := identifier.local_index
	// Register parameters are a prefix in declaration order. The parameter's
	// own index addresses the common case where every preceding parameter is
	// in a register. Captured parameters can leave gaps in that prefix.
	if index < u32(bindings.len) {
		binding := unsafe { items + index }
		if binding.local_type == 1 && binding.local_index == index && binding.name == identifier.name {
			return int(index)
		}
	}
	for position in 0 .. bindings.len {
		binding := unsafe { items + position }
		if binding.local_type != 1 || binding.local_index > index { break }
		if binding.local_index == index && binding.name == identifier.name { return position }
	}
	return none
}

fn (mut generator BytecodeGenerator) expression_register(expression &Expression) ?Operand {
	if expression.kind.tag != .identifier_expr { return none }
	return generator.identifier_register(expression.kind.identifier() or { return none })
}

fn (mut generator BytecodeGenerator) assignment_register(expression &Expression) ?Operand {
	if expression.kind.tag != .identifier_expr { return none }
	return generator.identifier_register_access(expression.kind.identifier() or { return none }, true)
}

fn (mut generator BytecodeGenerator) load_identifier(expression &Expression, dst Operand) ! {
	if local := generator.expression_register(expression) {
		generator.emit(Instruction{ op: .mov, dst: dst, lhs: local })
	} else {
		generator.emit(Instruction{
			op:         .get_binding
			dst:        dst
			identifier: generator.identifier(identifier_name(expression)!)
			strict:     generator.strict
			target:     static_binding_target(expression)
		})
	}
}

// binding_hints.v: `target` marks identifiers that no direct eval can shadow,
// and those that scope analysis resolves to the global environment.
fn static_binding_target(expression &Expression) u32 {
	identifier := expression.kind.identifier() or { return 0 }
	if identifier.is_inside_scope_with_eval || identifier.is_inside_with { return 0 }
	return if identifier.is_global { global_binding_scope } else { static_binding_scope }
}

fn (mut generator BytecodeGenerator) store_identifier(expression &Expression, value Operand) ! {
	if local := generator.assignment_register(expression) {
		generator.emit(Instruction{ op: .mov, dst: local, lhs: value })
	} else {
		generator.emit(Instruction{
			op:         .set_binding
			lhs:        value
			identifier: generator.identifier(identifier_name(expression)!)
			strict:     generator.strict
		})
	}
}
