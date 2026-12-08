// Copyright (c) 2026-present, the Ladybird developers.
//
// SPDX-License-Identifier: BSD-2-Clause

module libjs

import os
import platform

const omit_fixed_function_var_references = os.getenv('VOX_LIBJS_OMIT_FIXED_FUNCTION_VAR_REFERENCES') != '0'
const inline_first_scope_identifier = os.getenv('VOX_LIBJS_INLINE_FIRST_SCOPE_IDENTIFIER') != '0'

// Scope analysis for the parser — translated from scope_collector.rs.

// === Enums ===

enum ScopeType {
	function_scope
	program_scope
	block_scope
	for_loop_scope
	with_scope
	catch_scope
	class_static_init
	class_field
	class_declaration
}

enum ScopeLevel {
	not_top_level
	script_top_level
	module_top_level
	function_top_level
	static_init_top_level
}

fn (sl ScopeLevel) is_top_level() bool {
	return sl != .not_top_level
}

// === Variable flags (bitflags) ===

const var_flag_empty = u16(0)
const var_flag_var = u16(1 << 0)
const var_flag_lexical = u16(1 << 1)
const var_flag_function = u16(1 << 2)
const var_flag_catch_parameter = u16(1 << 3)
const var_flag_forbidden_lexical = u16(1 << 4)
const var_flag_forbidden_var = u16(1 << 5)
const var_flag_bound = u16(1 << 6)
const var_flag_parameter_candidate = u16(1 << 7)
const var_flag_referenced_in_formal_parameters = u16(1 << 8)
// Function-level declarations are also vars, but unlike `var arguments` they
// replace the implicit arguments object. Keep that identity out of the flags
// used to reject lexical redeclarations.
const var_flag_function_declaration = u16(1 << 9)
const var_flag_import = u16(1 << 10)

// === Data structures ===

struct ScopeVariable {
mut:
	flags          u16
	var_identifier ?&Identifier
}

struct IdentifierGroup {
mut:
	captured_by_nested_function bool
	used_inside_with_statement  bool
	first_identifier            &Identifier = unsafe { nil }
	identifiers                 []&Identifier
	declaration_kind            int // 0=none, 1=var, 2=let, 3=const
}

// A singleton borrows its pointer slot for read-only resolution. Additions
// promote it to an owned list before the first pointer can be changed.
@[inline]
fn (group &IdentifierGroup) references() []&Identifier {
	if group.first_identifier == unsafe { nil } { return group.identifiers }
	return array{
		data:         unsafe { &group.first_identifier }
		len:          1
		cap:          1
		element_size: int(sizeof(voidptr))
		flags:        .nofree
	}
}

@[inline]
fn (mut group IdentifierGroup) append_identifier(id &Identifier) {
	if group.first_identifier != unsafe { nil } {
		group.identifiers = [group.first_identifier, id]
		group.first_identifier = unsafe { nil }
	} else if inline_first_scope_identifier && group.identifiers.len == 0 {
		group.first_identifier = id
	} else {
		group.identifiers << id
	}
}

struct PendingIdentifierGroup {
	key   string
	group IdentifierGroup
}

struct HoistableFunction {
mut:
	name             Utf16String
	block_scope_data ?&ScopeData
}

struct ParameterName {
	name    Utf16String
	is_rest bool
}

struct ScopeRecord {
mut:
	scope_type  ScopeType
	scope_level ScopeLevel
	scope_data  ?&ScopeData

	variables          map[string]ScopeVariable
	identifier_groups  map[string]IdentifierGroup
	functions_to_hoist []HoistableFunction

	// Parameter tracking
	has_function_parameters  bool
	has_duplicate_parameters bool
	parameter_names          []ParameterName

	// Flags
	contains_access_to_arguments_object_in_non_strict_mode bool
	contains_direct_call_to_eval                           bool
	contains_await_expression                              bool
	poisoned_by_eval_in_scope_chain                        bool
	eval_in_current_function                               bool
	uses_this_from_environment                             bool
	uses_this                                              bool
	is_arrow_function                                      bool
	is_function_declaration                                bool
	has_parameter_expressions                              bool

	// Tree (indices into ScopeCollector.records)
	parent    int // -1 = none
	top_level int // -1 = none
	children  []int
}

fn ScopeRecord.new(scope_type ScopeType, scope_level ScopeLevel, scope_data ?&ScopeData) ScopeRecord {
	return ScopeRecord{
		scope_type:  scope_type
		scope_level: scope_level
		scope_data:  scope_data
		parent:      -1
		top_level:   -1
	}
}

fn (sr &ScopeRecord) is_top_level() bool {
	return sr.scope_level.is_top_level()
}

fn (mut sr ScopeRecord) variable(key string) &ScopeVariable {
	if key !in sr.variables {
		sr.variables[key] = ScopeVariable{}
	}
	return unsafe { &sr.variables[key] }
}

fn (sr &ScopeRecord) has_flag(name []u16, flags u16) bool {
	key := string_from_utf16_lossy(name)
	if v := sr.variables[key] {
		return v.flags & flags != 0
	}
	return false
}

fn (sr &ScopeRecord) get_parameter_index(name []u16) int {
	// Iterate backwards to return the last parameter with the same name.
	for i := sr.parameter_names.len - 1; i >= 0; i-- {
		if utf16_equals(sr.parameter_names[i].name.as_slice(), name) {
			return i
		}
	}
	return -1
}

fn (sr &ScopeRecord) has_rest_parameter_with_name(name []u16) bool {
	for param in sr.parameter_names {
		if param.is_rest && utf16_equals(param.name.as_slice(), name) {
			return true
		}
	}
	return false
}

fn (sr &ScopeRecord) has_hoistable_function_named(name []u16) bool {
	for f in sr.functions_to_hoist {
		if utf16_equals(f.name.as_slice(), name) {
			return true
		}
	}
	return false
}

// === Helper: ancestor scope iteration ===

fn last_function_scope(index int, records []ScopeRecord) int {
	mut i := index
	for i >= 0 {
		if records[i].scope_type == .function_scope || records[i].scope_type == .class_static_init {
			return i
		}
		i = records[i].parent
	}
	return -1
}

// === ScopeCollector ===

struct ScopeError {
	message string
	line    u32
	column  u32
}

struct SavedScopeFlags {
	index                      int
	uses_this                  bool
	uses_this_from_environment bool
}

struct ScopeCollectorState {
mut:
	records_len int
	current     int
	errors_len  int
	saved_flags []SavedScopeFlags
}

struct ScopeCollector {
mut:
	records []ScopeRecord
	current int // -1 = none
	errors  []ScopeError
	workspace &platform.Arena = unsafe { nil }
	workspace_entry platform.ArenaEntry
	worker_workspace ?platform.ThreadScratchScope
	in_workspace bool
}

fn ScopeCollector.new() ScopeCollector {
	return ScopeCollector{
		current: -1
	}
}

const retain_scope_analysis_storage = os.getenv('VOX_LIBJS_RETAIN_SCOPE_ANALYSIS') != ''
const retain_worker_scope_analysis_storage = os.getenv('VOX_LIBJS_RETAIN_WORKER_SCOPE_ANALYSIS') != ''

fn (mut sc ScopeCollector) begin_workspace() {
	$if prealloc {
		if retain_scope_analysis_storage { return }
		if platform.arena_thread_is_current() {
			sc.workspace = platform.new_arena('LibJS parser scope analysis')
		} else if !retain_worker_scope_analysis_storage {
			workspace := platform.begin_thread_scratch('LibJS parser scope analysis')
			workspace.suspend()
			sc.worker_workspace = workspace
		}
	}
}

fn (mut sc ScopeCollector) release_workspace() {
	$if prealloc {
		if worker := sc.worker_workspace {
			worker.finish()
			sc.worker_workspace = none
		}
		if sc.workspace == unsafe { nil } { return }
		// Reset large workspaces before giving their backing blocks to the
		// recycler so dead parser data does not overlap the first render.
		if sc.workspace.usage().used >= 1024 * 1024 {
			sc.workspace.reset()
		}
		sc.workspace.release()
		sc.workspace = unsafe { nil }
	}
}

// Scope maps, identifier groups and parser checkpoints can be discarded once
// the AST has been annotated. Only methods that build this bookkeeping enter
// the workspace. AST nodes and the published scope data stay with the caller.
fn (mut sc ScopeCollector) enter_workspace() bool {
	$if prealloc {
		if sc.in_workspace { return false }
		if sc.workspace != unsafe { nil } {
			sc.workspace_entry = sc.workspace.enter()
		} else if worker := sc.worker_workspace {
			worker.resume()
		} else {
			return false
		}
		sc.in_workspace = true
		return true
	}
	return false
}

fn (mut sc ScopeCollector) leave_workspace(entered bool) {
	$if prealloc {
		if !entered { return }
		if sc.workspace != unsafe { nil } {
			sc.workspace.leave(sc.workspace_entry)
		} else if worker := sc.worker_workspace {
			worker.suspend()
		}
		sc.in_workspace = false
	}
}

fn (mut sc ScopeCollector) drain_errors() []ParserError {
	mut result := []ParserError{}
	for e in sc.errors {
		result << ParserError{
			message: if sc.workspace != unsafe { nil } || sc.worker_workspace != none { e.message.clone() } else { e.message }
			line:    e.line
			column:  e.column
		}
	}
	sc.errors = []ScopeError{}
	return result
}

fn (mut sc ScopeCollector) already_declared_error(name []u16, line u32, column u32) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	sc.errors << ScopeError{
		message: "Identifier '${string_from_utf16_lossy(name)}' already declared"
		line:    line
		column:  column
	}
}

fn (sc &ScopeCollector) has_errors() bool {
	return sc.errors.len > 0
}

fn (sc &ScopeCollector) has_current_scope() bool {
	return sc.current >= 0
}

fn (mut sc ScopeCollector) save_state() ScopeCollectorState {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	mut saved_flags := []SavedScopeFlags{}
	if sc.current >= 0 {
		mut i := sc.current
		for i >= 0 {
			if sc.records[i].scope_type == .function_scope {
				saved_flags << SavedScopeFlags{
					index:                      i
					uses_this:                  sc.records[i].uses_this
					uses_this_from_environment: sc.records[i].uses_this_from_environment
				}
			}
			i = sc.records[i].parent
		}
	}
	return ScopeCollectorState{
		records_len: sc.records.len
		current:     sc.current
		errors_len:  sc.errors.len
		saved_flags: saved_flags
	}
}

fn (mut sc ScopeCollector) load_state(state ScopeCollectorState) {
	saved_len := state.records_len
	// These are private growable buffers, not shared views. A slice loses
	// spare capacity and makes every subsequent append copy the whole scope
	// prefix after speculative arrow parsing. Delete the discarded tail in
	// place, also clearing its conservative GC roots.
	sc.records.delete_many(saved_len, sc.records.len - saved_len)
	sc.current = state.current
	sc.errors.delete_many(state.errors_len, sc.errors.len - state.errors_len)
	// Opening a scope appends its record index to the parent's children.
	// Only the suffix can refer to records removed by this rollback.
	if sc.current >= 0 {
		mut parent := &sc.records[sc.current]
		mut kept := parent.children.len
		for kept > 0 && parent.children[kept - 1] >= saved_len {
			kept--
		}
		parent.children.delete_many(kept, parent.children.len - kept)
	}
	// Restore flags on ancestor function scopes.
	for saved in state.saved_flags {
		if saved.index < sc.records.len {
			sc.records[saved.index].uses_this = saved.uses_this
			sc.records[saved.index].uses_this_from_environment = saved.uses_this_from_environment
		}
	}
}

// === Open/close scopes ===

fn (mut sc ScopeCollector) open_scope(scope_type ScopeType, scope_data ?&ScopeData, scope_level ScopeLevel) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.records.len
	mut record := ScopeRecord.new(scope_type, scope_level, scope_data)
	record.parent = sc.current

	if scope_type != .function_scope && record.scope_data == none {
		if sc.current >= 0 {
			record.scope_data = sc.records[sc.current].scope_data
		}
	}

	if scope_level == .not_top_level {
		if sc.current >= 0 {
			record.top_level = sc.records[sc.current].top_level
		}
	} else {
		record.top_level = index
	}

	sc.records << record
	if sc.current >= 0 {
		sc.records[sc.current].children << index
	}
	sc.current = index
}

fn (mut sc ScopeCollector) close_scope() {
	index := sc.current
	if index < 0 {
		panic('close_scope with no current scope')
	}

	parent_index := sc.records[index].parent
	if parent_index >= 0 {
		if !sc.records[index].has_function_parameters {
			call_arguments := sc.records[index].contains_access_to_arguments_object_in_non_strict_mode
			eval := sc.records[index].contains_direct_call_to_eval
			contains_await := sc.records[index].contains_await_expression
			if call_arguments {
				sc.records[parent_index].contains_access_to_arguments_object_in_non_strict_mode = true
			}
			if eval {
				sc.records[parent_index].contains_direct_call_to_eval = true
			}
			if contains_await {
				sc.records[parent_index].contains_await_expression = true
			}
		} else if sc.records[index].is_arrow_function
			&& sc.records[index].contains_access_to_arguments_object_in_non_strict_mode {
			// Arrow functions do not own an arguments object. Propagate access
			// through the arrow scope even if it declares formal parameters.
			sc.records[parent_index].contains_access_to_arguments_object_in_non_strict_mode = true
		}
	}

	sc.current = sc.records[index].parent
}

fn (mut sc ScopeCollector) open_program_scope(program_type ProgramType) {
	level := if program_type == .script {
		ScopeLevel.script_top_level
	} else {
		ScopeLevel.module_top_level
	}
	sc.open_scope(.program_scope, none, level)
}

fn (mut sc ScopeCollector) open_function_scope(function_name ?Utf16String) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	sc.open_scope(.function_scope, none, .function_top_level)
	if fn_name := function_name {
		if fn_name.len() > 0 {
			index := sc.current
			sc.records[index].variable(string_from_utf16_lossy(fn_name.as_slice())).flags |= var_flag_bound
		}
	}
}

fn (mut sc ScopeCollector) open_block_scope() {
	sc.open_scope(.block_scope, none, .not_top_level)
}

fn (mut sc ScopeCollector) open_for_loop_scope() {
	sc.open_scope(.for_loop_scope, none, .not_top_level)
}

fn (mut sc ScopeCollector) open_with_scope() {
	sc.open_scope(.with_scope, none, .not_top_level)
}

fn (mut sc ScopeCollector) open_catch_scope() {
	sc.open_scope(.catch_scope, none, .not_top_level)
}

fn (mut sc ScopeCollector) open_static_init_scope() {
	sc.open_scope(.class_static_init, none, .static_init_top_level)
}

fn (mut sc ScopeCollector) open_class_field_scope() {
	sc.open_scope(.class_field, none, .not_top_level)
}

fn (mut sc ScopeCollector) open_class_declaration_scope(class_name ?Utf16String) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	sc.open_scope(.class_declaration, none, .not_top_level)
	if cn := class_name {
		if cn.len() > 0 {
			index := sc.current
			sc.records[index].variable(string_from_utf16_lossy(cn.as_slice())).flags |= var_flag_bound
		}
	}
}

// === Declaration registration ===

fn (mut sc ScopeCollector) add_lexical_declaration(name InternedName, declaration_line u32, declaration_column u32) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 {
		return
	}
	mut variable := sc.records[index].variable(name.key)
	if variable.flags & (var_flag_var | var_flag_forbidden_lexical | var_flag_function | var_flag_lexical | var_flag_import) != 0 {
		sc.already_declared_error(name.text.as_slice(), declaration_line, declaration_column)
	}
	variable.flags |= var_flag_lexical
}

fn (mut sc ScopeCollector) add_var_declaration(name InternedName, id &Identifier, declaration_line u32, declaration_column u32) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 {
		return
	}

	sc.register_identifier_key(id, name.key, int(DeclarationKind.var_kind))

	mut scope_index := index
	for {
		mut variable := sc.records[scope_index].variable(name.key)
		if variable.flags & (var_flag_lexical | var_flag_function | var_flag_forbidden_var | var_flag_import) != 0 {
			sc.already_declared_error(name.text.as_slice(), declaration_line, declaration_column)
		}
		variable.flags |= var_flag_var
		variable.var_identifier = id
		if sc.records[scope_index].is_top_level() {
			break
		}
		scope_index = sc.records[scope_index].parent
		if scope_index < 0 {
			break
		}
	}
}

fn (mut sc ScopeCollector) add_function_declaration(fn_name Utf16String, name_identifier ?&Identifier, function_kind FunctionKind, strict_mode bool, declaration_line u32, declaration_column u32) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 {
		return
	}
	scope_level := sc.records[index].scope_level
	key := string_from_utf16_lossy(fn_name.as_slice())

	// Register the name identifier so it participates in scope analysis.
	if name_id := name_identifier {
		sc.register_identifier_key(name_id, key, none)
	}

	mut variable := sc.records[index].variable(key)
	if scope_level != .not_top_level && scope_level != .module_top_level {
		variable.flags |= var_flag_var | var_flag_function_declaration
		variable.var_identifier = name_identifier
	} else {
		existing_flags := variable.flags

		if existing_flags & (var_flag_var | var_flag_lexical | var_flag_import) != 0 {
			sc.already_declared_error(fn_name.as_slice(), declaration_line, declaration_column)
		}

		if function_kind != .normal || strict_mode {
			if existing_flags & var_flag_function != 0 {
				sc.already_declared_error(fn_name.as_slice(), declaration_line, declaration_column)
			}
			variable.flags |= var_flag_lexical
			return
		}

		if existing_flags & var_flag_lexical == 0 {
			block_scope := sc.records[index].scope_data
			sc.records[index].functions_to_hoist << HoistableFunction{
				name:             fn_name.clone()
				block_scope_data: block_scope
			}
		}

		variable.flags |= var_flag_function
	}
}

// Imported names are lexical module bindings, including for redeclaration checks.
fn (mut sc ScopeCollector) add_import_binding(name []u16, declaration_line u32, declaration_column u32) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 { return }
	mut variable := sc.records[index].variable(string_from_utf16_lossy(name))
	if variable.flags & (var_flag_var | var_flag_function | var_flag_lexical | var_flag_import) != 0 {
		sc.already_declared_error(name, declaration_line, declaration_column)
	}
	variable.flags |= var_flag_import
}

fn (mut sc ScopeCollector) add_catch_parameter_pattern(name_slices [][]u16) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 {
		return
	}
	for name in name_slices {
		sc.records[index].variable(string_from_utf16_lossy(name)).flags |= var_flag_forbidden_var | var_flag_bound | var_flag_catch_parameter
	}
}

fn (mut sc ScopeCollector) add_catch_parameter_identifier(name []u16, id &Identifier) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 {
		return
	}
	mut variable := sc.records[index].variable(string_from_utf16_lossy(name))
	variable.flags |= var_flag_var | var_flag_bound | var_flag_catch_parameter
	variable.var_identifier = id
}

// === Identifier registration ===

fn (mut sc ScopeCollector) check_labelled_function_declaration(name []u16, line u32, column u32) {
	if sc.current >= 0 && sc.records[sc.current].has_flag(name, var_flag_lexical) {
		sc.already_declared_error(name, line, column)
	}
}

fn (mut sc ScopeCollector) register_identifier(id &Identifier, name []u16, declaration_kind ?int) {
	if sc.current < 0 {
		return
	}
	sc.register_identifier_key(id, string_from_utf16_lossy(name), declaration_kind)
}

// register_identifier() with the name's UTF-8 key already formed (ParserNames).
fn (mut sc ScopeCollector) register_identifier_key(id &Identifier, key string, declaration_kind ?int) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 {
		return
	}
	dk_int := if dk := declaration_kind { dk } else { 0 }
	// Borrow the value on a hit. Insertion on a miss can move map storage.
	mut group := unsafe {
		&sc.records[index].identifier_groups[key] or {
			entry := if inline_first_scope_identifier {
				IdentifierGroup{first_identifier: id, declaration_kind: dk_int}
			} else {
				IdentifierGroup{
					identifiers:      [id]
					declaration_kind: dk_int
				}
			}
			sc.records[index].identifier_groups[key] = entry
			return
		}
	}
	group.append_identifier(id)
	if dk_int != 0 && group.declaration_kind == 0 {
		group.declaration_kind = dk_int
	}
}

fn (mut record ScopeRecord) merge_identifier_group(key string, incoming IdentifierGroup) {
	mut group := unsafe {
		&record.identifier_groups[key] or {
			record.identifier_groups[key] = incoming
			return
		}
	}
	if incoming.first_identifier != unsafe { nil } {
		group.append_identifier(incoming.first_identifier)
	} else if group.first_identifier != unsafe { nil } && incoming.identifiers.len > 0 {
		mut identifiers := []&Identifier{cap: incoming.identifiers.len + 1}
		identifiers << group.first_identifier
		identifiers << incoming.identifiers
		group.identifiers = identifiers
		group.first_identifier = unsafe { nil }
	} else {
		group.identifiers << incoming.identifiers
	}
	group.captured_by_nested_function = group.captured_by_nested_function
		|| incoming.captured_by_nested_function
	group.used_inside_with_statement = group.used_inside_with_statement
		|| incoming.used_inside_with_statement
}

// === Function parameters ===

fn (mut sc ScopeCollector) register_parameter_binding(index int, key string, identifier ?&Identifier) {
	if id := identifier { sc.register_identifier_key(id, key, none) }
	flags := var_flag_parameter_candidate | var_flag_forbidden_lexical
	mut variable := unsafe {
		&sc.records[index].variables[key] or {
			sc.records[index].variables[key] = ScopeVariable{flags: flags}
			return
		}
	}
	if variable.flags & var_flag_parameter_candidate != 0 {
		sc.records[index].has_duplicate_parameters = true
	}
	variable.flags |= flags
}

fn (mut sc ScopeCollector) set_function_parameters(parameters []FunctionParameter, parameter_info []ParamInfo) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	index := sc.current
	if index < 0 { return }
	sc.records[index].has_function_parameters = true
	mut names := []ParameterName{cap: parameters.len}
	mut has_parameter_expressions := false
	mut info_index := 0
	for parameter in parameters {
		if parameter.default_value != none { has_parameter_expressions = true }
		match parameter.binding {
			IdentifierBinding {
				identifier := parameter.binding.identifier
				info := if info_index < parameter_info.len {
					entry := parameter_info[info_index]
					info_index++
					entry
				} else {
					ParamInfo{name: InternedName{text: identifier.name, key: identifier.name_string()},
						is_rest: parameter.is_rest}
				}
				// Parsed names share their read-only identifier text with scope metadata.
				if !info.is_from_pattern {
					push_within_capacity(mut names, ParameterName{name: info.name.text, is_rest: info.is_rest})
				}
				sc.register_parameter_binding(index, info.name.key, identifier)
			}
			BindingPatternBinding {
				if parameter.binding.pattern.contains_expression() { has_parameter_expressions = true }
				// Reserve the original formal index. The names inside the pattern
				// are declared in order and have no individual parameter slots.
				push_within_capacity(mut names, ParameterName{})
				for info_index < parameter_info.len && parameter_info[info_index].is_from_pattern {
					info := parameter_info[info_index]
					sc.register_parameter_binding(index, info.name.key, info.identifier)
					info_index++
				}
			}
		}
	}
	sc.records[index].parameter_names = names
	sc.records[index].has_parameter_expressions = has_parameter_expressions

	// Mark non-parameter names referenced during formal parameter parsing.
	if has_parameter_expressions {
		mut names_to_mark := []string{}
		for gname, _ in sc.records[index].identifier_groups {
			if gname in sc.records[index].variables {
				if unsafe { sc.records[index].variables[gname] }.flags & var_flag_forbidden_lexical != 0 {
					continue
				}
			}
			names_to_mark << gname
		}
		for nm in names_to_mark {
			if nm !in sc.records[index].variables {
				sc.records[index].variables[nm] = ScopeVariable{}
			}
			unsafe {
				sc.records[index].variables[nm].flags |= var_flag_referenced_in_formal_parameters
			}
		}
	}
}

// === Scope node ===

fn (mut sc ScopeCollector) set_scope_node(scope &ScopeData) {
	index := sc.current
	if index < 0 {
		return
	}
	sc.records[index].scope_data = scope
	for i in 0 .. sc.records[index].functions_to_hoist.len {
		if sc.records[index].functions_to_hoist[i].block_scope_data == none {
			sc.records[index].functions_to_hoist[i].block_scope_data = scope
		}
	}
}

// === Flag setters ===

fn (mut sc ScopeCollector) set_contains_direct_call_to_eval() {
	index := sc.current
	if index < 0 {
		return
	}
	sc.records[index].contains_direct_call_to_eval = true
	sc.records[index].poisoned_by_eval_in_scope_chain = true
	sc.records[index].eval_in_current_function = true
}

fn (mut sc ScopeCollector) set_contains_access_to_arguments_object_in_non_strict_mode() {
	index := sc.current
	if index < 0 {
		return
	}
	sc.records[index].contains_access_to_arguments_object_in_non_strict_mode = true
}

fn (mut sc ScopeCollector) set_contains_await_expression() {
	index := sc.current
	if index < 0 {
		return
	}
	sc.records[index].contains_await_expression = true
}

fn (mut sc ScopeCollector) set_uses_this() {
	index := sc.current
	if index < 0 {
		return
	}
	closest_fn := last_function_scope(index, sc.records)
	this_from_env := closest_fn >= 0 && sc.records[closest_fn].is_arrow_function

	// Collect ancestor indices first to avoid borrow issues.
	mut ancestors := []int{}
	mut ai := index
	for ai >= 0 {
		ancestors << ai
		ai = sc.records[ai].parent
	}
	for si in ancestors {
		if sc.records[si].scope_type == .function_scope {
			sc.records[si].uses_this = true
			if this_from_env {
				sc.records[si].uses_this_from_environment = true
			}
		}
	}
}

fn (mut sc ScopeCollector) set_uses_new_target() {
	index := sc.current
	if index < 0 {
		return
	}
	mut ancestors := []int{}
	mut ai := index
	for ai >= 0 {
		ancestors << ai
		ai = sc.records[ai].parent
	}
	for si in ancestors {
		if sc.records[si].scope_type == .function_scope {
			sc.records[si].uses_this = true
			sc.records[si].uses_this_from_environment = true
		}
	}
}

fn (mut sc ScopeCollector) set_is_arrow_function() {
	index := sc.current
	if index < 0 {
		return
	}
	sc.records[index].is_arrow_function = true
}

fn (mut sc ScopeCollector) set_is_function_declaration() {
	index := sc.current
	if index < 0 {
		return
	}
	sc.records[index].is_function_declaration = true
}

// === Getters ===

fn (sc &ScopeCollector) contains_direct_call_to_eval() bool {
	if sc.current >= 0 {
		return sc.records[sc.current].contains_direct_call_to_eval
	}
	return false
}

fn (sc &ScopeCollector) uses_this_from_environment() bool {
	if sc.current >= 0 {
		return sc.records[sc.current].uses_this_from_environment
	}
	return false
}

fn (sc &ScopeCollector) uses_this() bool {
	if sc.current >= 0 {
		return sc.records[sc.current].uses_this
	}
	return false
}

fn (sc &ScopeCollector) contains_await_expression() bool {
	if sc.current >= 0 {
		return sc.records[sc.current].contains_await_expression
	}
	return false
}

fn (sc &ScopeCollector) can_have_using_declaration() bool {
	if sc.current >= 0 {
		return sc.records[sc.current].scope_level != .script_top_level
	}
	return true
}

fn (sc &ScopeCollector) has_declaration_in_current_function(name []u16) bool {
	if sc.current < 0 {
		return false
	}
	fn_scope := last_function_scope(sc.current, sc.records)
	stop := if fn_scope >= 0 { sc.records[fn_scope].parent } else { -1 }
	mut declaring_flags := var_flag_lexical | var_flag_var | var_flag_parameter_candidate
	if fn_scope >= 0 && sc.records[fn_scope].scope_type == .function_scope
		&& !sc.records[fn_scope].is_arrow_function {
		// A var in a function with its own arguments object is that object's
		// binding. Arrow functions have no implicit object and keep a real var.
		// Catch parameters still shadow it, including simple catches marked as vars.
		declaring_flags = var_flag_lexical | var_flag_function | var_flag_function_declaration
			| var_flag_parameter_candidate | var_flag_catch_parameter
	}
	mut si := sc.current
	for si >= 0 {
		if si == stop {
			break
		}
		if sc.records[si].has_flag(name, declaring_flags) {
			return true
		}
		if sc.records[si].has_hoistable_function_named(name) {
			return true
		}
		si = sc.records[si].parent
	}
	return false
}

// === Post-parse analysis ===

fn (mut sc ScopeCollector) analyze(initiated_by_eval bool) {
	sc.analyze_inner(initiated_by_eval, false)
}

fn (mut sc ScopeCollector) analyze_as_dynamic_function() {
	sc.analyze_inner(false, true)
}

fn (mut sc ScopeCollector) analyze_inner(initiated_by_eval bool, suppress_globals bool) {
	if sc.records.len > 0 {
		mut pending := []PendingIdentifierGroup{}
		sc.analyze_recursive(0, -1, initiated_by_eval, suppress_globals, mut pending)
	}
}

fn (mut sc ScopeCollector) analyze_recursive(index int, enclosing_function_scope int, initiated_by_eval bool, suppress_globals bool, mut pending []PendingIdentifierGroup) {
	// Analysis updates records and their maps without changing the records array.
	mut scope := unsafe { &sc.records[index] }
	function_scope := if scope.scope_type in [.function_scope, .class_static_init] {
		index
	} else {
		enclosing_function_scope
	}
	// Process children first (bottom-up traversal).
	for child_index in scope.children {
		sc.analyze_recursive(child_index, function_scope, initiated_by_eval, suppress_globals, mut pending)
	}

	// 1. Propagate eval() flags from children to parent.
	sc.propagate_eval_poisoning(index)
	// 2. Match identifier references to declarations; optimize as locals.
	sc.resolve_identifiers(mut scope, function_scope, initiated_by_eval, suppress_globals, mut pending)
	// 3. Annex B: hoist block-scoped functions to enclosing function scope.
	sc.hoist_functions(index)

	// 4. For function-like scopes, build the var declaration list.
	if scope.scope_data != none {
		st := scope.scope_type
		needs_fsd := (st == .function_scope && scope.has_function_parameters)
			|| st == .class_static_init || st == .class_field
		if needs_fsd {
			sc.build_function_scope_data(scope)
		}
	}
}

fn (mut sc ScopeCollector) propagate_eval_poisoning(index int) {
	parent_index := sc.records[index].parent
	if parent_index >= 0 {
		if sc.records[index].contains_direct_call_to_eval
			|| sc.records[index].poisoned_by_eval_in_scope_chain {
			sc.records[parent_index].poisoned_by_eval_in_scope_chain = true
		}
		if sc.records[index].eval_in_current_function
			&& sc.records[index].scope_type != .function_scope {
			sc.records[parent_index].eval_in_current_function = true
		}
	}
}

fn (mut sc ScopeCollector) mark_parent_capture(parent int, key string) {
	workspace := sc.enter_workspace()
	defer { sc.leave_workspace(workspace) }
	mut group := unsafe {
		&sc.records[parent].identifier_groups[key] or {
			sc.records[parent].identifier_groups[key] = IdentifierGroup{
				captured_by_nested_function: true
			}
			return
		}
	}
	group.captured_by_nested_function = true
}

fn (mut sc ScopeCollector) resolve_identifiers(mut scope ScopeRecord, function_scope int, initiated_by_eval bool, suppress_globals bool, mut pending []PendingIdentifierGroup) {
	// V maps retain insertion order, matching upstream's IndexMap. Local
	// variable indices follow the first registration, including propagated uses.
	// Defer regular propagation until after explicit parent capture markers.
	for key, original_group in scope.identifier_groups {
		mut group := original_group
		identifiers := group.references()

		// Annotate each Identifier AST node with its declaration kind.
		if group.declaration_kind != 0 {
			for id in identifiers {
				unsafe {
					id.declaration_kind = u8(group.declaration_kind)
				}
			}
		}

		var_flags := if v := scope.variables[key] {
			v.flags
		} else {
			var_flag_empty
		}

		// Determine what kind of local variable this is (if any).
		mut local_var_kind := -1 // -1 = none
		if scope.is_top_level() && var_flags & var_flag_var != 0 {
			local_var_kind = int(LocalVarKind.var_kind)
		} else if var_flags & var_flag_lexical != 0 {
			local_var_kind = int(LocalVarKind.let_or_const)
		} else if var_flags & var_flag_function != 0 {
			local_var_kind = int(LocalVarKind.function_kind)
		}

		// Identifier text is interned outside the parse arena; compiled code
		// keeps local names after release_syntax() frees that arena.
		local_name := if identifiers.len > 0 { *identifiers[0].name } else { Utf16String{} }
		name_u16 := local_name.as_slice()
		// Non-arrow functions implicitly declare `arguments` as a local.
		if scope.scope_type == .function_scope && !scope.is_arrow_function
			&& utf16_equals_ascii(name_u16, 'arguments') {
			local_var_kind = int(LocalVarKind.arguments_object)
		}

		if scope.scope_type == .catch_scope && var_flags & var_flag_catch_parameter != 0 {
			local_var_kind = int(LocalVarKind.catch_clause_parameter)
		}

		// Parameter expression handling.
		if var_flags & var_flag_referenced_in_formal_parameters != 0
			&& var_flags & var_flag_var != 0 && var_flags & var_flag_forbidden_lexical == 0 {
			parent_index := scope.parent
			if parent_index >= 0 {
				sc.mark_parent_capture(parent_index, key)
			}
			continue
		}

		hoistable := scope.has_hoistable_function_named(name_u16)

		// ClassDeclaration with IsBound: skip entirely.
		if scope.scope_type == .class_declaration && var_flags & var_flag_bound != 0 {
			continue
		}

		// Function expression name binding.
		if scope.scope_type == .function_scope
			&& !scope.is_function_declaration && var_flags & var_flag_bound != 0 {
			for id in identifiers {
				unsafe {
					id.is_inside_scope_with_eval = true
				}
			}
		}

		if scope.scope_type == .class_declaration {
			local_var_kind = -1
		}

		mut is_function_parameter := false
		if scope.scope_type == .function_scope {
			if var_flags & var_flag_parameter_candidate != 0
				&& (!scope.contains_access_to_arguments_object_in_non_strict_mode
				|| scope.has_rest_parameter_with_name(name_u16)) {
				is_function_parameter = true
			} else if var_flags & var_flag_forbidden_lexical != 0 {
				continue
			}
		}

		if scope.scope_type == .function_scope && hoistable {
			continue
		}

		// These declarations install nondeletable bindings before executing
		// their scope. Child resolution propagates any intervening with or
		// eval context along with the identifier.
		scope_type := scope.scope_type
		module_binding := scope_type == .program_scope
			&& scope.scope_level == .module_top_level
			&& var_flags & (var_flag_var | var_flag_lexical | var_flag_function) != 0
		local_lexical := scope_type in [.function_scope, .block_scope, .for_loop_scope]
			&& var_flags & var_flag_lexical != 0
		// FunctionDeclarationInstantiation creates ordinary var bindings with
		// CanBeDeleted=false. Parameter expressions may use a separate scope.
		function_var := omit_fixed_function_var_references && scope_type == .function_scope
			&& !scope.has_parameter_expressions
			&& var_flags & var_flag_var != 0
			&& var_flags & (var_flag_function_declaration | var_flag_forbidden_lexical) == 0
		if (module_binding || local_lexical || function_var) && !initiated_by_eval
			&& !group.used_inside_with_statement && !scope.poisoned_by_eval_in_scope_chain {
			for id in identifiers {
				unsafe {
					id.has_fixed_declarative_binding = !id.is_inside_scope_with_eval
				}
			}
		}

		if scope.scope_type == .program_scope {
			// Module declarations live in the module environment, not the global one.
			is_module_declaration := scope.scope_level == .module_top_level
				&& var_flags & (var_flag_var | var_flag_lexical | var_flag_function | var_flag_import) != 0
			can_use_global := !(suppress_globals || group.used_inside_with_statement
				|| initiated_by_eval || is_module_declaration)
			if can_use_global {
				for id in identifiers {
					unsafe {
						if !id.is_inside_scope_with_eval {
							id.is_global = true
						}
					}
				}
			}
		} else if local_var_kind >= 0 || is_function_parameter {
			if hoistable {
				continue
			}

			// Propagate captured-by-nested for parameter expressions.
			if scope.has_parameter_expressions && group.captured_by_nested_function
				&& var_flags & var_flag_var != 0 && var_flags & var_flag_forbidden_lexical == 0 {
				parent_index := scope.parent
				if parent_index >= 0 {
					sc.mark_parent_capture(parent_index, key)
				}
			}

			if !group.captured_by_nested_function && !group.used_inside_with_statement {
				if scope.poisoned_by_eval_in_scope_chain {
					continue
				}

				mut local_scope := function_scope
				if local_scope < 0 {
					if group.declaration_kind == int(DeclarationKind.var_kind) {
						continue
					}
					local_scope = scope.top_level
				}

				if local_scope >= 0 {
					if sd := sc.records[local_scope].scope_data {
						unsafe {
							if is_function_parameter {
								argument_index := scope.get_parameter_index(name_u16)
								if argument_index >= 0 {
									for id in identifiers {
										id.local_index = u32(argument_index)
										id.local_type = 1 // argument
									}
								} else {
									lvi := u32(sd.local_variables.len)
									sd.local_variables << LocalVariable{
										name: local_name
										kind: .var_kind
									}
									for id in identifiers {
										id.local_index = lvi
										id.local_type = 2 // variable
									}
								}
							} else {
								kind := LocalVarKind(local_var_kind)
								lvi := u32(sd.local_variables.len)
								sd.local_variables << LocalVariable{
									name: local_name
									kind: kind
								}
								if kind == .arguments_object {
									sd.references_implicit_arguments = true
								}
								for id in identifiers {
									id.local_index = lvi
									id.local_type = 2 // variable
								}
							}
						}
					}
				}
			}
		} else {
			if scope.has_function_parameters
				|| scope.scope_type == .class_field
				|| scope.scope_type == .class_static_init {
				group.captured_by_nested_function = true
			}

			if scope.scope_type == .with_scope {
				group.used_inside_with_statement = true
				for id in identifiers {
					unsafe { id.is_inside_with = true }
				}
			}

			if scope.eval_in_current_function {
				for id in identifiers {
					unsafe {
						id.is_inside_scope_with_eval = true
					}
				}
			}

			workspace := if pending.len == pending.cap { sc.enter_workspace() } else { false }
			pending << PendingIdentifierGroup{key, group}
			sc.leave_workspace(workspace)
		}
	}

	parent_index := scope.parent
	if parent_index >= 0 {
		workspace := sc.enter_workspace()
		for entry in pending {
			sc.records[parent_index].merge_identifier_group(entry.key, entry.group)
		}
		sc.leave_workspace(workspace)
	}
	// Resolution runs after the children have returned, so every scope can
	// reuse this buffer once its entries have been merged into its parent.
	pending.clear()
	scope.identifier_groups = map[string]IdentifierGroup{}
}

fn (mut sc ScopeCollector) build_function_scope_data(scope &ScopeRecord) {
	scope_data := scope.scope_data or { return }

	arguments_key := 'arguments'
	arguments_flags := if v := scope.variables[arguments_key] {
		v.flags
	} else {
		var_flag_empty
	}

	mut vars_to_initialize := []VarToInit{}
	mut non_local_var_count := 0
	mut non_local_var_count_for_parameter_expressions := 0

	// Keep the last declaration of each name, in source order, including
	// function declarations wrapped in one or more labels.
	workspace := sc.enter_workspace()
	mut seen_function_names := map[string]int{}
	mut has_body_lexical_declarations := false
	mut body_function_count := 0
	child_items := scope_data.children
	for i in 0 .. child_items.len {
		child := unsafe { &child_items[i] }
		match child.kind.tag {
			.class_declaration { has_body_lexical_declarations = true }
			.variable_declaration {
				if child.kind.decl_kind != .var_kind { has_body_lexical_declarations = true }
			}
			.function_declaration, .labelled {
				if function := child.function_declaration_for_labelled_item() {
					body_function_count++
					if name := function.kind.func_name() {
						seen_function_names[name.name_string()] = i
					}
				}
			}
			else {}
		}
	}
	mut last_declarations := []int{cap: seen_function_names.len}
	for _, child_index in seen_function_names {
		last_declarations << child_index
	}
	last_declarations.sort()
	sc.leave_workspace(workspace)
	functions_to_initialize := []FunctionToInit{len: last_declarations.len, init: FunctionToInit{
		child_index: last_declarations[index]
	}}

	for vname, var_ in scope.variables {
		if var_.flags & var_flag_var == 0 {
			continue
		}

		is_parameter := var_.flags & var_flag_forbidden_lexical != 0
		is_function_name := vname in seen_function_names

		mut name := Utf16String{}
		mut local_info := ?LocalBinding(none)
		if var_ident := var_.var_identifier {
			// The identifier and the scope key describe the same declaration.
			// Its parser-owned text remains valid through bytecode generation.
			name = var_ident.name
			if var_ident.is_local() {
				local_info = LocalBinding{
					local_type: if var_ident.local_type == 1 {
						LocalType.argument
					} else {
						LocalType.variable
					}
					index:      var_ident.local_index
				}
			}
		} else {
			name = Utf16String.from_units(string_to_u16(vname))
		}

		if local_info == none {
			non_local_var_count_for_parameter_expressions++
			if !is_parameter {
				non_local_var_count++
			}
		}

		vars_to_initialize << VarToInit{
			name:             name
			is_parameter:     is_parameter
			is_function_name: is_function_name
			local:            local_info
		}
	}

	// Preserve declaration insertion order, matching the upstream scope metadata.

	fsd := &FunctionScopeData{
		functions_to_initialize:                       functions_to_initialize
		vars_to_initialize:                            vars_to_initialize
		has_body_lexical_declarations:                  has_body_lexical_declarations
		complete_function_hoist_plan:                   body_function_count == functions_to_initialize.len
		has_function_named_arguments:                  arguments_key in seen_function_names
		has_argument_parameter:                        arguments_flags & var_flag_forbidden_lexical != 0
		has_lexically_declared_arguments:              arguments_flags & var_flag_lexical != 0
		has_duplicate_parameters:                      scope.has_duplicate_parameters
		non_local_var_count:                           non_local_var_count
		non_local_var_count_for_parameter_expressions: non_local_var_count_for_parameter_expressions
	}

	unsafe {
		scope_data.function_scope_data = fsd
		// A function declaration named arguments supplies its own binding.
		scope_data.references_implicit_arguments = scope_data.references_implicit_arguments
			&& !fsd.has_function_named_arguments
		scope_data.uses_this = scope.uses_this
		scope_data.uses_this_from_environment = scope.uses_this_from_environment
		scope_data.contains_direct_call_to_eval = scope.contains_direct_call_to_eval
			|| scope.poisoned_by_eval_in_scope_chain
		scope_data.contains_access_to_arguments_object = scope.contains_access_to_arguments_object_in_non_strict_mode
	}
}

fn (mut sc ScopeCollector) hoist_functions(index int) {
	functions := sc.records[index].functions_to_hoist
	sc.records[index].functions_to_hoist = []HoistableFunction{}

	for function in functions {
		// A let/const or forbidden var with the same name blocks hoisting.
		if sc.records[index].has_flag(function.name.as_slice(), var_flag_lexical | var_flag_forbidden_var) {
			continue
		}

		if sc.records[index].is_top_level() {
			// AnnexB.3.3.1: Skip hoisting if the function name is a parameter name.
			if sc.records[index].has_flag(function.name.as_slice(), var_flag_forbidden_lexical) {
				continue
			}
			// AnnexB.3.3.1: Skip hoisting if the function name is "arguments"
			// and the function needs an arguments object.
			if utf16_equals_ascii(function.name.as_slice(), 'arguments')
				&& sc.records[index].contains_access_to_arguments_object_in_non_strict_mode
				&& sc.records[index].variables['arguments'].flags & var_flag_forbidden_lexical == 0 {
				continue
			}
			// Reached function/program scope — register the hoisted function name.
			if sd := sc.records[index].scope_data {
				unsafe {
					mut already_present := false
					for existing in sd.annexb_function_names {
						if existing == function.name {
							already_present = true
							break
						}
					}
					if !already_present {
						sd.annexb_function_names << function.name.clone()
					}
				}
			}
			// Mark all function declarations with this name in the block as hoisted.
			if block_sd := function.block_scope_data {
				unsafe {
					for ci in 0 .. block_sd.children.len {
						if declaration := block_sd.children[ci].function_declaration_for_labelled_item() {
							if fn_id := declaration.kind.func_name() {
								if fn_id.name == function.name {
									declaration.kind.is_hoisted = true
								}
							}
						}
					}
				}
			}
		} else {
			parent_index := sc.records[index].parent
			if parent_index >= 0 {
				if !sc.records[parent_index].has_flag(function.name.as_slice(),
					var_flag_lexical | var_flag_function) {
					workspace := sc.enter_workspace()
					sc.records[parent_index].functions_to_hoist << function
					sc.leave_workspace(workspace)
				}
			}
		}
	}
}

// === Helper: string to u16 (for map key back-conversion) ===

fn string_to_u16(s string) []u16 {
	return utf16(s)
}
