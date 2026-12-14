module libjs

import os
import platform
import processmetrics
import time

// Releasable syntax. A large source's syntax trees live in an arena of their
// own. Once compiled code stops asking for function bodies, release_syntax()
// frees that arena: function records stay valid (FunctionTable.insert
// allocates them outside the parse arena) and keep what calls of compiled
// bodies still read. ensure_syntax() parses the same text again and attaches
// the new bodies to the existing records by function-table index; the parse
// is deterministic, so the indices and source ranges match.

// Smaller sources are parsed for good; a scope per source would cost more.
const syntax_arena_minimum_bytes = 1024
const keep_parse_syntax = os.getenv('VOX_LIBJS_KEEP_SYNTAX') == '1'
const report_syntax_release = os.getenv('VOX_LIBJS_SYNTAX_DIAGNOSTICS') == '1'
const pack_released_identifiers = os.getenv('VOX_LIBJS_PACK_RELEASED_IDENTIFIERS') != '0'
// A released source is parsed again on demand, so release only sources that
// have not been compiled from for a while.
// The default idle period; VOX_LIBJS_SYNTAX_IDLE_MS overrides it
// (milliseconds). An embedder can shorten VM.syntax_idle_ns, for example
// while a document loads.
pub const syntax_release_idle_ns = syntax_release_idle_period()

fn syntax_release_idle_period() i64 {
	value := os.getenv('VOX_LIBJS_SYNTAX_IDLE_MS')
	return if value.len > 0 && value.i64() > 0 { value.i64() * i64(time.millisecond) } else { i64(3 * time.second) }
}

struct SyntaxParse {
	program                 Statement
	function_table          FunctionTable
	diagnostics             []SyntaxDiagnostic
	is_strict_mode          bool
	has_top_level_await     bool
	reached_recursion_limit bool
}

// parse_source_with_options() for a source whose syntax may be released later.
pub fn parse_source_releasable(source string, source_type SourceType, options ParseOptions) &ParsedSource {
	if keep_parse_syntax || source.len < syntax_arena_minimum_bytes {
		return parse_source_with_options(source, source_type, options)
	}
	parsed, scope := parse_syntax_scope(source, source_type, options, false)
	return releasable_source_record(source, source_type, options, parsed, scope)
}

// The worker returns syntax only when it can replace the normal parse. The
// calling thread reports syntax errors and applies its own native stack limit.
pub fn preparse_source_releasable(source string, source_type SourceType, options ParseOptions) ?&ParsedSource {
	if keep_parse_syntax || source.len < syntax_arena_minimum_bytes { return none }
	parsed, scope := parse_syntax_scope(source, source_type, options, false)
	if parsed.diagnostics.len != 0 || parsed.reached_recursion_limit {
		mut rejected := scope
		rejected.discard('libjs-syntax')
		return none
	}
	return releasable_source_record(source, source_type, options, parsed, scope)
}

fn releasable_source_record(source string, source_type SourceType, options ParseOptions,
	parsed SyntaxParse, scope platform.DetachedThreadScratch) &ParsedSource {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	releasable := parsed.diagnostics.len == 0 && !parsed.reached_recursion_limit
	result := &ParsedSource{
		source_text:             source
		program:                 parsed.program
		function_table:          parsed.function_table
		diagnostics:             parsed.diagnostics.clone()
		is_strict_mode:          parsed.is_strict_mode
		has_top_level_await:     parsed.has_top_level_await
		reached_recursion_limit: parsed.reached_recursion_limit
		syntax_scope:            scope
		syntax_attached:         releasable
		syntax_type:             source_type
		syntax_recursion_depth:  options.max_recursion_depth
	}
	return result
}

// Parses into a thread scratch scope that any thread may later discard; module
// sources are parsed on background workers and released on the main thread.
fn parse_syntax_scope(source string, source_type SourceType, options ParseOptions, records_in_arena bool) (SyntaxParse, platform.DetachedThreadScratch) {
	scratch := platform.begin_thread_scratch('libjs-syntax')
	parsed := parse_syntax(source, source_type, options, records_in_arena)
	return parsed, scratch.detach()
}

fn parse_syntax(source string, source_type SourceType, options ParseOptions, records_in_arena bool) SyntaxParse {
	program_type := if source_type == .module { ProgramType.module } else { ProgramType.script }
	mut parser := Parser.new(source_utf16(source), program_type)
	parser.function_table.records_in_arena = records_in_arena
	parser.scope_collector.begin_workspace()
	defer {
		parser.scope_collector.release_workspace()
		parser.release_scratch_pages()
	}
	parser.recursion_limit = if options.max_recursion_depth == 0 {
		max_parser_recursion_depth
	} else if options.max_recursion_depth > 1024 {
		u32(1024)
	} else { options.max_recursion_depth }
	program := parser.parse_program(false)
	if !parser.has_errors() {
		parser.scope_collector.analyze(false)
	}
	mut diagnostics := []SyntaxDiagnostic{}
	for diagnostic in parser.errors {
		diagnostics << SyntaxDiagnostic{diagnostic.message, diagnostic.line, diagnostic.column}
	}
	for diagnostic in parser.scope_collector.drain_errors() {
		diagnostics << SyntaxDiagnostic{diagnostic.message, diagnostic.line, diagnostic.column}
	}
	data := program.kind.program_data() or { panic('parser returned a non-program root') }
	return SyntaxParse{
		program:                 program
		function_table:          parser.function_table
		diagnostics:             diagnostics
		is_strict_mode:          data.is_strict_mode
		has_top_level_await:     data.has_top_level_await
		reached_recursion_limit: parser.recursion_limit_reached
	}
}

fn class_field_initializer_body(expression Expression) Statement {
	return Statement{range: expression.range, kind: StatementKind{tag: .class_field_initializer, expression_: &Expression{...expression}}}
}

// Class field initializers and static blocks: records outside the function
// table that release_syntax() and ensure_syntax() must also cover.
fn (source &ParsedSource) register_synthesized_record(record &JsFunctionData) {
	if source == unsafe { nil } || !source.syntax_attached { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut owner := unsafe { &ParsedSource(source) }
	owner.synthesized_records << unsafe { &JsFunctionData(record) }
}

pub fn (source &ParsedSource) syntax_is_released() bool {
	return source.syntax_released
}

// Frees the syntax trees. Compiled bodies keep running; any later compile
// from this source calls ensure_syntax() first.
pub fn (source &ParsedSource) release_syntax() {
	if !source.syntax_attached || source.syntax_released { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut owner := unsafe { &ParsedSource(source) }
	mut entries := []?&JsFunctionData{cap: owner.function_table.entries.len}
	for entry in owner.function_table.entries {
		if record := entry {
			mut data := unsafe { &JsFunctionData(record) }
			data.detach_syntax()
		}
		entries << entry
	}
	for record in owner.synthesized_records {
		mut data := unsafe { &JsFunctionData(record) }
		data.detach_syntax()
	}
	// ParsedSource's syntax fields are immutable to every other caller.
	unsafe {
		mut table := &FunctionTable(&owner.function_table)
		table.entries = entries
		table.class_element_bodies = map[u32]Statement{}
		mut program := &Statement(&owner.program)
		*program = Statement{}
	}
	owner.syntax_scope.discard('libjs-syntax')
	owner.syntax_attached = false
	owner.syntax_released = true
	owner.syntax_last_function_use = 0
}

// Parses a released source again and attaches the bodies to its records.
pub fn (source &ParsedSource) ensure_syntax() ! {
	if !source.syntax_released { return }
	stage := processmetrics.begin_thread_instruction_substage('libjs_syntax_reparse')
	defer { stage.finish() }
	if report_syntax_release { eprintln('LibJS syntax: parsing a released source again (${source.source_text.len} B)') }
	mut owner := unsafe { &ParsedSource(source) }
	parsed, scope := parse_syntax_scope(source.source_text, source.syntax_type,
		ParseOptions{max_recursion_depth: source.syntax_recursion_depth}, true)
	mut arena := scope
	// Bodies attach to every record, also to those nothing used yet.
	if owner.function_table.stored != unsafe { nil } {
		for index in 0 .. owner.function_table.entries.len { owner.function_table.record(index) or { continue } }
	}
	if parsed.diagnostics.len != 0 || parsed.reached_recursion_limit
		|| parsed.function_table.entries.len != owner.function_table.entries.len {
		arena.discard('libjs-syntax')
		return error('LibJS could not parse a released source again')
	}
	for index, entry in owner.function_table.entries {
		record := entry or { continue }
		fresh := parsed.function_table.entries[index] or {
			arena.discard('libjs-syntax')
			return error('LibJS function table changed when parsing a released source')
		}
		if fresh.source_text_start != record.source_text_start || fresh.source_text_end != record.source_text_end {
			arena.discard('libjs-syntax')
			return error('LibJS function ranges changed when parsing a released source')
		}
	}
	for record in owner.synthesized_records {
		if record.source_text_start !in parsed.function_table.class_element_bodies {
			arena.discard('libjs-syntax')
			return error('LibJS class element moved when parsing a released source')
		}
	}
	for record in owner.synthesized_records {
		mut data := unsafe { &JsFunctionData(record) }
		data.body = parsed.function_table.class_element_bodies[record.source_text_start] or { continue }
		data.released = false
	}
	for index, entry in owner.function_table.entries {
		record := entry or { continue }
		fresh := parsed.function_table.entries[index] or { continue }
		mut data := unsafe { &JsFunctionData(record) }
		data.body = fresh.body
		data.parameters = fresh.parameters
		data.stored_parameters = 0
		data.released = false
	}
	unsafe {
		mut program := &Statement(&owner.program)
		*program = parsed.program
	}
	owner.syntax_scope = arena
	owner.syntax_attached = true
	owner.syntax_released = false
}

// Called on every compile from `source`: registers a releasable source with
// the VM and restarts its idle period.
fn (mut vm VM) note_syntax_use(source &ParsedSource) {
	vm.note_syntax_use_for_compile(source, false)
}

fn (mut vm VM) note_syntax_use_for_compile(source &ParsedSource, demand_function bool) {
	if source == unsafe { nil } || (!source.syntax_attached && !source.syntax_released) { return }
	mut owner := unsafe { &ParsedSource(source) }
	owner.syntax_last_use = time.sys_mono_now()
	if demand_function && owner.syntax_type == .module {
		owner.syntax_last_function_use = owner.syntax_last_use
	}
	if report_syntax_release && vm.syntax_report_realm == none && vm.has_running_execution_context() {
		vm.syntax_report_realm = vm.current_realm()
	}
	if !vm.syntax_release_requested && vm.host_wants_syntax_release != unsafe { nil } {
		vm.syntax_release_requested = true
		vm.host_wants_syntax_release()
	}
	if !owner.syntax_registered {
		persistent := platform.enter_persistent()
		vm.syntax_sources << owner
		platform.leave_persistent(persistent)
		owner.syntax_registered = true
	}
}

// VOX_LIBJS_SYNTAX_DIAGNOSTICS: how much of a source its functions compiled
// before release (source bytes of nested functions count in each).
fn (vm &VM) report_compiled_functions(source &ParsedSource) {
	realm := vm.syntax_report_realm or { return }
	mut functions, mut compiled := 0, 0
	mut bytes, mut compiled_bytes := i64(0), i64(0)
	for entry in source.function_table.entries {
		data := entry or { continue }
		size := i64(data.source_text_end) - i64(data.source_text_start)
		functions++
		bytes += size
		if voidptr(data) in realm.function_executable_cache {
			compiled++
			compiled_bytes += size
		}
	}
	head := source.source_text[..if source.source_text.len < 72 { source.source_text.len } else { 72 }].replace('\n', ' ')
	eprintln('LibJS syntax release source: ${source.source_text.len} B, scope ${source.syntax_scope.capacity()} B, ${compiled}/${functions} functions compiled, ${compiled_bytes}/${bytes} function source bytes, ${source.syntax_type} ${voidptr(source)} ${head}')
}

// Hydration often calls more functions from a module after a fetch resolves.
// Honor the host's longer interval only for modules compiled on demand. Keep
// the native template grace period anchored to the original idle deadline.
struct ModuleSyntaxBudget {
mut:
	remaining i64
}

fn (vm &VM) syntax_deadline(source &ParsedSource, deadline i64, mut budget ModuleSyntaxBudget) i64 {
	if vm.module_function_idle_ns <= 0 || source.syntax_last_function_use == 0 {
		return deadline
	}
	mut active_until := source.syntax_last_function_use + vm.module_function_idle_ns
	// Walk attached sources in the same order for timer selection and release.
	// Charge even when a later template deadline already protects this source.
	if budget.remaining > 0 {
		capacity := source.syntax_scope.capacity()
		if capacity > 0 && capacity <= budget.remaining {
			budget.remaining -= capacity
			active_until += vm.module_function_idle_ns
		}
	}
	return if active_until > deadline { active_until } else { deadline }
}

// Release syntax once both the source and any demand compilation are idle.
// The embedder calls this when the page is idle; returns the number released.
pub fn (mut vm VM) release_idle_syntax(now_ns i64) int {
	mut released := 0
	mut released_bytes := i64(0)
	mut recent := 0
	mut budget := ModuleSyntaxBudget{remaining: vm.module_function_grace_bytes}
	for source in vm.syntax_sources {
		if source.syntax_released || !source.syntax_attached { continue }
		idle_deadline := source.syntax_last_use + vm.syntax_idle_ns
		if now_ns < vm.syntax_deadline(source, idle_deadline, mut budget)
			|| vm.defer_native_template_syntax_release(source, idle_deadline, now_ns) {
			recent++
			continue
		}
		if report_syntax_release {
			released_bytes += source.syntax_scope.capacity()
			vm.report_compiled_functions(source)
		}
		source.release_syntax()
		vm.write_code_cache(source)
		released++
	}
	vm.request_code_cache_completion()
	if report_syntax_release {
		eprintln('LibJS syntax release: ${released} sources (${released_bytes} B of scope capacity), ${recent} used within the idle period, ${vm.syntax_sources.len} registered')
	}
	return released
}

// When the earliest attached source becomes idle, or none when every
// registered source is released. The next compile from a released source
// then calls host_wants_syntax_release again.
pub fn (mut vm VM) next_idle_syntax_release_ns() ?i64 {
	due := vm.earliest_idle_syntax_release_ns() or {
		vm.syntax_release_requested = false
		return none
	}
	return due
}

fn (vm &VM) earliest_idle_syntax_release_ns() ?i64 {
	mut next := i64(0)
	mut found := false
	mut budget := ModuleSyntaxBudget{remaining: vm.module_function_grace_bytes}
	for source in vm.syntax_sources {
		if source.syntax_released || !source.syntax_attached { continue }
		due := vm.syntax_deadline(source, vm.native_template_syntax_deadline(source,
			source.syntax_last_use + vm.syntax_idle_ns), mut budget)
		if !found || due < next {
			next = due
			found = true
		}
	}
	if !found { return none }
	return next
}

fn (function &ECMAScriptFunction) parsed_source() ?&ParsedSource {
	if function.source == unsafe { nil } || function.source.parsed_source == unsafe { nil } { return none }
	return function.source.parsed_source
}

@[heap]
struct ReleasedIdentifier {
mut:
	identifier Identifier
	name       Utf16String
}

fn copy_released_identifier(identifier &Identifier) &Identifier {
	name := identifier.name
	if !pack_released_identifiers || !name.has_plain_code_units() {
		return &Identifier{...*identifier, name: &Utf16String{...name.clone()}}
	}
	// Keep the identifier, its name view, and the units in one persistent
	// allocation. Either pointer can outlive the discarded syntax arena.
	header_size := int(sizeof(ReleasedIdentifier))
	unit_bytes := name.count * int(sizeof(u16))
	mut retained := unsafe { &ReleasedIdentifier(vcalloc(header_size + unit_bytes)) }
	retained.identifier = *identifier
	if unit_bytes > 0 {
		units := unsafe { &u16(&u8(retained) + header_size) }
		unsafe { vmemcpy(units, name.units, unit_bytes) }
		retained.name = Utf16String{units: units, count: name.count}
	}
	retained.identifier.name = &retained.name
	return &retained.identifier
}

fn (mut data JsFunctionData) detach_syntax() {
	if data.released { return }
	if name := data.name {
		data.name = copy_released_identifier(name)
	}
	simple := data.simple_parameters()
	data.released_simple_parameters = simple
	data.released_needs_arguments = data.syntax_needs_arguments_binding()
	data.released_field_initializer = data.body.kind.tag == .class_field_initializer
	mut skeleton := []FunctionParameter{cap: data.parameters.len}
	mut bound_names := []Utf16String{}
	for parameter in data.parameters {
		if parameter.binding is IdentifierBinding {
			copied := copy_released_identifier(parameter.binding.identifier)
			skeleton << FunctionParameter{binding: IdentifierBinding{identifier: copied}, is_rest: parameter.is_rest}
			if !simple { bound_names << *copied.name }
		} else {
			// Calls of complex lists read only their bound names.
			skeleton << FunctionParameter{binding: IdentifierBinding{identifier: &Identifier{}}, is_rest: parameter.is_rest}
			for name in parameter_bound_names(parameter) { bound_names << name.clone() }
		}
	}
	data.released_bound_names = bound_names
	data.parameters = skeleton
	data.body = Statement{}
	data.released = true
}

fn (data &JsFunctionData) is_field_initializer() bool {
	if data.released { return data.released_field_initializer }
	return data.body.kind.tag == .class_field_initializer
}

// needs_arguments_binding() for a parser-owned function, from its syntax.
fn (data &JsFunctionData) syntax_needs_arguments_binding() bool {
	if data.is_arrow_function { return false }
	scope := data.body.kind.scope() or { return false }
	if function_data := scope.function_scope_data {
		if function_data.has_argument_parameter { return false }
		if data.simple_parameters() && (function_data.has_function_named_arguments
			|| function_data.has_lexically_declared_arguments) { return false }
	}
	$if test {
		if argument_elision_disabled_for_test { return true }
	}
	return data.parsing_insights.might_need_arguments_object
		|| data.parsing_insights.contains_direct_call_to_eval
		|| scope.contains_direct_call_to_eval || scope.contains_access_to_arguments_object
		|| scope.references_implicit_arguments
}
