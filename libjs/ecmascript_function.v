module libjs

import os
import platform
import processmetrics

const function_prototype_key = PropertyName.from_str('prototype')
const function_constructor_key = PropertyName.from_str('constructor')
const default_export_identifier = utf16_string('*default*')
const default_export_name = utf16_string('default')
// Same-build memory comparison for ordinary function creation.
const eager_function_prototypes = os.getenv('VOX_LIBJS_EAGER_FUNCTION_PROTOTYPES') != ''
const keep_closure_allocation_size = os.getenv('VOX_LIBJS_KEEP_CLOSURE_ALLOCATION_SIZE') != ''
const pack_closure_records = os.getenv('VOX_LIBJS_PACK_CLOSURE_RECORDS') != '0'
const direct_call_this_initialization = os.getenv('VOX_LIBJS_DIRECT_CALL_THIS_INITIALIZATION') != '0'
const specialize_ordinary_function_calls = os.getenv('VOX_LIBJS_SPECIALIZE_ORDINARY_FUNCTION_CALLS') != '0'
const specialize_ordinary_interface_calls = os.getenv('VOX_LIBJS_SPECIALIZE_ORDINARY_INTERFACE_CALLS') != '0'
const use_parser_function_declarations = os.getenv('VOX_LIBJS_USE_PARSER_FUNCTION_DECLARATIONS') != '0'
const use_parser_function_lexicals = os.getenv('VOX_LIBJS_USE_PARSER_FUNCTION_LEXICALS') != '0'
const use_complete_function_hoist_plan = os.getenv('VOX_LIBJS_USE_COMPLETE_FUNCTION_HOIST_PLAN') != '0'

// Runtime/ECMAScriptFunctionObject.cpp: ordinary calls retain their defining
// environment and allocate an independent interpreter frame. Executables use
// this port's instruction-index ABI rather than upstream inline frames.
@[heap]
struct ECMAScriptFunction {
mut:
	object &Object
	realm_ &Realm
	data &JsFunctionData
	source &Executable
	environment ?Environment
	private_environment &PrivateEnvironment = unsafe { nil }
	script_or_module ScriptOrModule
	// The original name stays live if script replaces or deletes the name property.
	inferred_name &PrimitiveString = unsafe { nil }
	executable &Executable = unsafe { nil }
	field_initializer_name PropertyName
	// Own properties of the last object this function constructed, reserved
	// in the next one (internal_construct, BaseClassFunction.internal_construct).
	constructed_properties u32
	has_field_initializer_name bool
}

@[heap]
struct ECMAScriptFunctionStorage {
mut:
	callable CallableObjectStorage
	function ECMAScriptFunction
}

// The object is first so a JavaScript Value retains the whole allocation.
// FunctionObject and ConstructorFunction may also reach its interior record.
fn allocate_ecmascript_callable(realm &Realm, prototype ?&Object) (&Object, &ECMAScriptFunction) {
	padding := if keep_closure_allocation_size { 48 } else { 0 }
	if pack_closure_records {
		bytes := object_allocation_size(int(sizeof(ECMAScriptFunctionStorage))) + padding
		mut storage := unsafe { &ECMAScriptFunctionStorage(vcalloc(bytes)) }
		object := storage.callable.initialize_callable(realm, prototype, false)
		return object, &storage.function
	}
	object := Object.create_callable(realm, prototype, false)
	function := unsafe { &ECMAScriptFunction(vcalloc(int(sizeof(ECMAScriptFunction)) + padding)) }
	return object, function
}

fn create_ecmascript_function(mut vm VM, source &Executable, index u32, named_expression bool, inferred_name ?Utf16String, ordinary bool) !&Object {
	data := source.parsed_source.function_table.get(FunctionId{id: index})
	return create_ecmascript_function_data(mut vm, source, data, named_expression, inferred_name, ordinary)
}

fn create_ecmascript_function_data(mut vm VM, source &Executable, data &JsFunctionData, named_expression bool, inferred_name ?Utf16String, ordinary bool) !&Object {
	return create_ecmascript_function_in_environment(mut vm, source, data, named_expression, inferred_name, ordinary,
		vm.current_context().lexical_environment, vm.current_context().private_environment, vm.current_context().script_or_module)
}

fn create_ecmascript_function_in_environment(mut vm VM, source &Executable, data &JsFunctionData, named_expression bool, inferred_name ?Utf16String, ordinary bool,
	defining_environment ?Environment, private_environment ?&PrivateEnvironment, script_or_module ScriptOrModule) !&Object {
	vm.expose_current_call_environment()
	realm := vm.realm()
	function_prototype := match data.kind {
		.normal { realm.function_prototype }
		.async_kind { realm.async_function_prototype }
		.generator { realm.generator_function_prototype }
		.async_generator { realm.async_generator_function_prototype }
	}
	mut object, mut function := allocate_ecmascript_callable(realm, function_prototype)
	// length, name and, for constructors and generators, prototype.
	has_prototype := (ordinary && !data.is_arrow_function && data.kind == .normal)
		|| data.kind in [.generator, .async_generator]
	object.reserve_properties(if has_prototype { 3 } else { 2 })
	mut environment := defining_environment
	// Named function expressions have a private immutable self binding.
	mut named := ?&DeclarativeEnvironment(none)
	if named_expression {
		name := data.name or { return error('Missing named expression') }
		mut scope := DeclarativeEnvironment.create(environment)
		scope.create_immutable_binding(mut vm, name.name, false)!
		environment = Environment(scope)
		named = scope
	}
	// Initialize the allocation directly. V materializes even a by-value
	// literal of this heap-only type as a second allocation.
	function.object = object
	function.realm_ = realm
	function.data = data
	function.source = source
	function.environment = environment
	function.private_environment = private_environment or { unsafe { nil } }
	function.script_or_module = script_or_module
	object.set_callable(FunctionObject(function))
	if ordinary && !data.is_arrow_function && data.kind == .normal { object.mut_function_slots().constructor = ConstructorFunction(function) }
	object.set_function_length(f64(data.function_length))
	text := if data.name == none { inferred_name or { Utf16String.new() } } else { function.name_for_call_stack() }
	property_name := object.set_function_name_text(mut vm, text)
	if data.name == none && inferred_name != none {
		// Keep special UTF-16 storage metadata if the property reused a
		// canonical string cell. Ordinary names share the property's cell.
		function.inferred_name = if text.storage_ == unsafe { nil } { property_name } else { &PrimitiveString{utf16: text} }
	}
	validate_function_source_range(source, data)!
	// [[SourceText]] is a view of the immutable SourceCode the callable retains
	// through its executable; source_text() forms it when it is read.
	if scope := named {
		mut binding := unsafe { scope }
		binding.initialize_binding(mut vm, data.name or { panic('missing function name') }.name, Value.from_object(object), .normal)!
	}
	if has_prototype {
		// Keep the own entry and its insertion order even before the value
		// is observed. A direct write may replace it without allocating.
		value := if eager_function_prototypes { function.create_default_prototype() } else { js_undefined() }
		object.define_absent_property(function_prototype_key, value, attribute_writable)
		if !eager_function_prototypes { object.mark_lazy_function_prototype(object.properties.len - 1) }
	}
	if mut tier := vm.native_tier {
		if tier.diagnostics { tier.activity.ecmascript_functions_created++ }
	}
	return object
}

fn (mut object Object) materialize_function_prototype(index int) Value {
	function := object.callable() or { panic('Missing callable for function prototype') }
	if function is ECMAScriptFunction {
		// A read in a disposable arena can publish the value on a longer-lived
		// function. Store both the prototype and its properties outside it.
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		value := function.create_default_prototype()
		object.set_own_property_value(index, value)
		return value
	}
	panic('Missing ECMAScript function for prototype')
}

fn (function &ECMAScriptFunction) create_default_prototype() Value {
	realm := function.realm_
	parent := match function.data.kind {
		.normal { realm.object_prototype }
		.generator { realm.generator_prototype }
		.async_generator { realm.async_generator_prototype }
		.async_kind { panic('Async functions have no default prototype') }
	}
	mut prototype := Object.create(realm, parent)
	if function.data.kind == .normal {
		prototype.reserve_properties(1)
		prototype.define_absent_property(function_constructor_key, Value.from_object(function.object), attribute_writable | attribute_configurable)
	}
	return Value.from_object(prototype)
}

fn validate_function_source_range(source &Executable, data &JsFunctionData) ! {
	code := source.source_code or { return error('Function executable is missing its source code') }
	if data.source_text_start > data.source_text_end || data.source_text_end > u32(code.unit_count()) {
		return error('Function source range is out of bounds')
	}
}

// [[SourceText]]: a view of the defining SourceCode, checked at creation.
fn (function &ECMAScriptFunction) source_text() ?Utf16String {
	code := function.source.source_code or { return none }
	start, end := int(function.data.source_text_start), int(function.data.source_text_end)
	if code.ascii_text.len > 0 { return utf16_string(code.ascii_text[start..end]) }
	units := code.code.as_slice()
	return Utf16String.from_units(units[start..end])
}

fn (function &ECMAScriptFunction) name_for_call_stack() Utf16String {
	if name := function.data.name {
		return if *name.name == default_export_identifier { default_export_name } else { *name.name }
	}
	return if function.inferred_name == unsafe { nil } { Utf16String.new() } else { function.inferred_name.utf16 }
}

fn (function &ECMAScriptFunction) realm() ?&Realm { return function.realm_ }

fn (mut function ECMAScriptFunction) compile(mut vm VM) !&Executable {
	return function.compile_with_lexical_registers(mut vm, LexicalRegisterExclusions{}, unsafe { nil })
}

fn (mut function ECMAScriptFunction) compile_with_lexical_registers(mut vm VM, exclusions LexicalRegisterExclusions, batch_stack_minimum &uint) !&Executable {
	if function.executable != unsafe { nil } { return function.executable }
	if cached := function.cached_function_compilation() {
		function.executable = cached
		return cached
	}
	stage := processmetrics.begin_thread_instruction_substage('libjs_function_prepare_executable')
	defer { stage.finish() }
	// Shared bodies and class elements are stored by code_cache.v.
	code_cacheable := function.can_share_function_compilation() || function.is_class_element()
	if function.data.released && code_cacheable {
		// Compiled by an earlier process (code_cache.v): no parse needed.
		if cached := vm.cached_function_executable(function) {
			function.executable = cached
			if function.can_share_function_compilation() { function.remember_function_compilation(cached) }
			return cached
		}
	}
	if parsed := function.parsed_source() {
		if function.data.released {
			if report_syntax_release && parsed.is_from_code_cache() {
				eprintln('LibJS code cache: compiling from syntax at ${function.data.source_text_start} (field initializer: ${function.data.is_field_initializer()}, shareable: ${function.can_share_function_compilation()})')
			}
			parsed.ensure_syntax()!
		}
		vm.note_syntax_use_for_compile(parsed, batch_stack_minimum == unsafe { nil })
	}
	mut stack_minimum := uint(0)
	if batch_stack_minimum != unsafe { nil } {
		// The synchronous batch stays on this native thread. Capture its
		// bound only when a body needs compilation, after any syntax restore.
		stack_minimum = *batch_stack_minimum
		if stack_minimum == 0 {
			stack_minimum = StackInfo.new().base + compiler_stack_reserve
			unsafe { *batch_stack_minimum = stack_minimum }
			if report_syntax_release { eprintln('LibJS native templates: captured compiler stack bounds') }
		}
	}
	mut generator := BytecodeGenerator{
		executable: &Executable{
			name: function.name_for_call_stack()
			registers_and_locals_count: reserved_register_count
			source_code: function.source.source_code
			parsed_source: function.source.parsed_source
			starting_line: function.source.starting_line
			native_cache_scope: 'function:${function.data.source_text_start}:${function.data.source_text_end}:${function.data.is_strict_mode}:${function.data.is_arrow_function}'
		}
		strict: function.data.is_strict_mode
		starting_line: function.source.starting_line
		range: function.data.body.range
		function_body: true
		generator_function: function.data.kind in [.generator, .async_generator]
		async_generator_function: function.data.kind == .async_generator
		compile_stack_minimum: stack_minimum
	}
	if generator.begin_compiler_output() {
		if mut tier := vm.native_tier {
			if tier.diagnostics { tier.activity.reserved_compiler_outputs++ }
		}
	}
	defer { generator.output_storage.finish() }
	function.prepare_register_bindings(mut generator, exclusions)
	// An anonymous function initializer embeds its field's name.
	mut field_name_dependent := false
	if function.data.body.kind.tag == .class_field_initializer {
		expression := function.data.body.kind.expression() or { return error('Missing field initializer') }
		mut value := Operand{}
		if expression.kind.tag == .function_expr && generator.executable.parsed_source.function_table.get(expression.kind.function_id).name == none {
			value = generator.temporary()
			field_name_dependent = true
			if !function.has_field_initializer_name { return error('Missing initializer field name') }
			key := function.field_initializer_name.to_value(mut vm)
			generator.emit(Instruction{op: .new_function_with_name, dst: value, lhs: generator.constant(key), identifier: expression.kind.function_id.id})
		} else { value = generator.expression(mut vm, expression)! }
		generator.emit(Instruction{op: .end, lhs: value})
	} else {
		scope := function.data.body.kind.scope() or { return error('Missing function body') }
		declarations := if use_parser_function_declarations { scope.function_scope_data } else { none }
		if data := declarations {
			// The parser lists vars from nested statements and hoists Annex B
			// declarations separately. If all lists are empty there is nothing
			// for the bytecode walk to collect.
			if data.vars_to_initialize.len != 0 || data.functions_to_initialize.len != 0
				|| scope.annexb_function_names.len != 0 {
				generator.collect_vars(&function.data.body)!
			} else if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.function_var_walks_skipped++ }
			}
		} else {
			generator.collect_vars(&function.data.body)!
		}
		if !function.data.simple_parameters() { generator.initialize_function_parameters(mut vm, function.data)! }
		// Scope analysis visits these statements while collecting hoisted
		// functions. Blocks and case clauses still initialize their own names.
		needs_lexicals := if data := declarations { data.has_body_lexical_declarations } else { true }
		if !use_parser_function_lexicals || needs_lexicals {
			generator.lexical_declarations(scope.children, false)!
		} else {
			mut realm := unsafe { &Realm(function.realm_) }
			realm.function_compilation_activity.lexical_declaration_walks_skipped++
		}
		if data := declarations {
			skip_hoist_walk := use_complete_function_hoist_plan && data.complete_function_hoist_plan
			if data.functions_to_initialize.len != 0 {
				generator.initialize_scoped_functions(scope.children, data.functions_to_initialize,
					!skip_hoist_walk)
			} else if !skip_hoist_walk {
				generator.initialize_functions(scope.children)
			}
			if mut tier := vm.native_tier {
				if tier.diagnostics {
					if data.functions_to_initialize.len != 0 { tier.activity.function_hoist_plans++ }
					if skip_hoist_walk { tier.activity.function_hoist_walks_skipped++ }
				}
			}
		} else {
			generator.initialize_functions(scope.children)
		}
		if generator.generator_function { generator.emit(Instruction{op: .generator_start}) }
		generator.body_statements(mut vm, scope.children)!
		generator.emit(Instruction{op: .end, lhs: generator.constant(js_undefined())})
	}
	if generator.rejected_lexicals.len > 0 {
		$if test { lexical_register_recompilations_for_test++ }
		generator.output_storage.finish()
		return function.compile_with_lexical_registers(mut vm, exclusions.with_rejected(generator.rejected_lexicals), batch_stack_minimum)
	}
	generator.executable.bytecode_length = u32(generator.executable.instructions.len)
	generator.publish_compiler_output()
	generator.executable.validate(0)!
	vm.remember_compiler_validation(generator.executable)
	function.executable = generator.executable
	function.remember_function_compilation(generator.executable)
	if code_cacheable && (!field_name_dependent || !function.field_initializer_name.is_symbol()) {
		vm.note_code_cache_function(function.source.parsed_source, function.data, generator.executable,
			if field_name_dependent { ?Utf16String(function.field_initializer_name.as_string()) } else { none },
			function.object != unsafe { nil })
	}
	return generator.executable
}

// The parser chose each name's last declaration in source order. If there are
// earlier declarations, the body emitter needs their IDs marked as well.
fn (mut generator BytecodeGenerator) initialize_scoped_functions(children []Statement, functions []FunctionToInit, scan_shadowed bool) {
	if scan_shadowed {
		for child_index in 0 .. children.len {
			child := unsafe { &children[child_index] }
			declaration := child.function_declaration_for_labelled_item() or { continue }
			generator.initialized_functions.set(u64(declaration.kind.function_id.id), 0)
		}
	}
	for function_ in functions {
		child := &children[function_.child_index]
		declaration := child.function_declaration_for_labelled_item() or { continue }
		name := declaration.kind.func_name() or { continue }
		if !scan_shadowed {
			generator.initialized_functions.set(u64(declaration.kind.function_id.id), 0)
		}
		dst := generator.temporary()
		generator.emit(Instruction{op: .new_function, dst: dst, identifier: declaration.kind.function_id.id})
		generator.emit(Instruction{op: .set_variable, lhs: dst, identifier: generator.identifier(name.name), strict: generator.strict})
	}
}

fn (mut function ECMAScriptFunction) internal_call(mut vm VM, this_value Value, arguments []Value) !Value {
	// Promise callbacks and bound targets can enter through FunctionObject,
	// bypassing the ordinary call dispatch used by bytecode.
	if specialize_ordinary_interface_calls && specialize_ordinary_function_calls
		&& function.data.kind == .normal {
		return function.execute_ordinary_body(mut vm, this_value, arguments, true)
	}
	if function.data.kind == .async_kind { return function.call_async(mut vm, this_value, arguments) }
	return function.call_with_new_target(mut vm, this_value, arguments, js_undefined(), none)
}

fn (mut function ECMAScriptFunction) call_with_new_target(mut vm VM, this_value Value, arguments []Value, new_target Value, class_constructor ?&BaseClassFunction) !Value {
	return function.call_body(mut vm, this_value, arguments, new_target, class_constructor, none)
}

struct OrdinaryFunctionCall {}

struct FunctionCallOptions {
	new_target Value
	class_constructor ?&BaseClassFunction
	async_execution ?&AsyncExecution
}

fn (mut function ECMAScriptFunction) call_ordinary_body(mut vm VM, this_value Value, arguments []Value) !Value {
	if !specialize_ordinary_function_calls {
		return function.call_body(mut vm, this_value, arguments, js_undefined(), none, none)
	}
	return function.execute_ordinary_body(mut vm, this_value, arguments, false)
}

@[inline]
fn (mut function ECMAScriptFunction) execute_ordinary_body(mut vm VM, this_value Value, arguments []Value, through_interface bool) !Value {
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.ordinary_function_body_entries++
			if through_interface { tier.activity.ordinary_interface_body_entries++ }
		}
	}
	return function.execute_body(mut vm, this_value, arguments, OrdinaryFunctionCall{})
}

fn (mut function ECMAScriptFunction) call_body(mut vm VM, this_value Value, arguments []Value, new_target Value, class_constructor ?&BaseClassFunction, async_execution ?&AsyncExecution) !Value {
	return function.execute_body(mut vm, this_value, arguments, FunctionCallOptions{
		new_target: new_target
		class_constructor: class_constructor
		async_execution: async_execution
	})
}

// Ordinary calls and other entries share frame ownership, binding setup and
// execution. The ordinary entry leaves constructor and suspension fields at
// their fresh-frame defaults.
fn (mut function ECMAScriptFunction) execute_body[T](mut vm VM, this_value Value, arguments []Value, options T) !Value {
	// compile() returns an existing body before considering a new compilation.
	executable := if function.executable != unsafe { nil } { function.executable } else { function.compile(mut vm)! }
	profile_sample := if function_body_profile_enabled { begin_function_body_profile(executable) } else { FunctionBodyProfileSample{} }
	defer { if function_body_profile_enabled { finish_function_body_profile(profile_sample) } }
	call_plan := function.call_plan(mut vm, executable)
	simple_parameters := call_plan.simple_parameters
	mut stack := vm.interpreter_stack()
	mark := stack.top()
	reusable_frame := $if T is OrdinaryFunctionCall {
		true
	} $else {
		function.data.kind == .normal && options.async_execution == none
	}
	mut frame := (if reusable_frame {
		stack.allocate_body_frame(executable, u32(arguments.len))
	} else { stack.allocate(executable.registers_and_locals_count, executable.constants, u32(arguments.len)) }) or {
		return vm.throw_error_type(.internal_error, .call_stack_size_exceeded)
	}
	defer { stack.release_body_frame(mut frame, mark) }
	mut environment := vm.obtain_call_environment(mut frame, function.environment)
	environment.set_function_object(FunctionObject(&function))
	$if T is FunctionCallOptions {
		if direct_call_this_initialization && u64(options.new_target.bits) != value_empty_bits {
			environment.new_target = options.new_target
		} else {
			environment.set_new_target(options.new_target)
		}
		environment.class_constructor = options.class_constructor
	}
	environment.home_object = function.object.function_slots.home_object
	frame.function = FunctionObject(&function)
	frame.realm = function.realm_
	frame.script_or_module = function.script_or_module
	frame.private_environment = if function.private_environment == unsafe { nil } { none } else { ?&PrivateEnvironment(function.private_environment) }
	frame.lexical_environment = Environment(environment)
	frame.variable_environment = Environment(environment)
	frame.passed_argument_count = u32(arguments.len)
	$if T is FunctionCallOptions {
		frame.async_execution = options.async_execution
		if function.data.kind in [.generator, .async_generator] {
			frame.generator_execution = &GeneratorExecution{
				function: &function
				realm: function.realm_
				state: .executing
				async_queue: if function.data.kind == .async_generator {
					?&AsyncGeneratorQueue(&AsyncGeneratorQueue{})
				} else { none }
			}
		}
	}
	derived_constructor := $if T is OrdinaryFunctionCall {
		false
	} $else {
		if constructor := options.class_constructor { constructor.derived } else { false }
	}
	frame.copy_prepared_call_arguments(arguments)
	vm.push_prepared_call_context(mut frame)!
	defer { vm.pop_current_context() }
	if function.data.is_arrow_function {
		environment.set_this_binding_status(.lexical)
	} else if !derived_constructor {
		bound_this := if function.data.is_strict_mode || this_value.is_object() {
			this_value
		} else if this_value.is_nullish() {
			Value.from_object(function.realm_.global_environment_record().global_this_value)
		} else {
			Value.from_object(this_value.to_object_with_prototypes(mut vm, realm_primitive_prototypes())!)
		}
		if direct_call_this_initialization && environment.this_binding_status == .uninitialized {
			// The fresh or recycled call environment has a concrete binding.
			// Later initialization, including super(), follows BindThisValue.
			environment.this_value = bound_this
			environment.this_binding_status = .initialized
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.direct_call_this_initializations++ }
			}
		} else {
			environment.bind_this_value(mut vm, bound_this)!
		}
		frame.this_value = bound_this
	}
	use_planned_parameters := use_simple_parameter_plan && simple_parameters && use_register_call_metadata()
		&& use_direct_call_bindings()
	if use_planned_parameters {
		if skip_empty_parameter_initialization && call_plan.parameter_slots.len == 0 {
			// Passed arguments already belong to the frame. Only formal
			// parameter binding initialization is empty in this plan.
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.empty_parameter_initializations_skipped++ }
			}
		} else {
			call_plan.initialize_simple_parameters(mut vm, mut frame, mut environment, executable.local_index_base, arguments)!
		}
	} else if !simple_parameters && !keep_call_binding_allocations {
		// Bytecode evaluates initializers later, after all parameter
		// bindings are present and uninitialized.
		if environment.bindings.len == 0 && environment.bindings.cap < call_plan.parameter_names.len {
			environment.bindings = []DeclarativeBinding{cap: call_plan.parameter_names.len}
		}
		for name in call_plan.parameter_names {
			if !environment.has_binding_named(name) { environment.create_mutable_binding(mut vm, name, false)! }
		}
	} else {
		initialize_call_parameters(mut vm, mut frame, mut environment, executable, call_plan, function.data.parameter_list(), arguments)!
	}
	has_arguments := call_plan.needs_arguments_binding(mut vm, function)
	if has_arguments {
		object := create_arguments_object(mut vm, &function, environment, arguments)!
		name := arguments_binding_name
		if function.data.is_strict_mode {
			environment.create_immutable_binding(mut vm, name, false)!
		} else { environment.create_mutable_binding(mut vm, name, false)! }
		environment.initialize_binding(mut vm, name, Value.from_object(object), .normal)!
	}
	if simple_parameters {
		if use_register_call_metadata() {
			if call_plan.environment_vars.len > 0 {
				// obtain_call_environment starts empty. Planned parameter setup
				// and the implicit arguments binding are its only earlier writes.
				if use_planned_parameters && !look_up_call_vars && call_plan.environment_vars.len <= 64 {
					call_plan.initialize_planned_call_vars(mut environment, has_arguments)
				} else {
					for name in call_plan.environment_vars { initialize_function_var(mut vm, mut environment, name)! }
				}
			}
		} else {
			for binding in executable.global_bindings {
				if executable.variable_in_register(binding.name) { continue }
				initialize_function_var(mut vm, mut environment, binding.name)!
			}
		}
	}
	direct_entry := vm.direct_native_body(executable, frame)
	returned := if direct_entry != unsafe { nil } {
		vm.run_native_body(mut frame, executable, direct_entry)!
	} else {
		vm.run_executable(mut frame, executable, 0, ExecutionLimits{})!
	}
	if frame.yield_is_await { return js_special_empty_value() }
	if derived_constructor {
		if returned.is_object() { return returned }
		if !returned.is_undefined() { return vm.throw_error(.type_error, 'Derived constructor returned a non-object value') }
		return environment.get_this_binding(mut vm)
	}
	return returned
}

fn initialize_call_parameters(mut vm VM, mut frame ExecutionContext, mut environment FunctionEnvironment,
	executable &Executable, call_plan &FunctionCallPlan, parameters []FunctionParameter, arguments []Value) ! {
	simple_parameters := call_plan.simple_parameters
	for index, parameter in parameters {
		if use_register_call_metadata() {
			// call_plan() matched parameter_slots.len to this parameter list.
			slot := unsafe { (&i64(call_plan.parameter_slots.data))[index] }
			if slot >= 0 {
				$if test {
					if register_call_metadata_diagnostics { register_call_metadata_reads++ }
				}
				value := if index < arguments.len { arguments[index] } else { js_undefined() }
				// run_executable() checks this layout; the plan's slot is a register binding.
				destination := executable.local_index_base + u32(slot)
				if destination >= u32(frame.values.len) { panic('Parameter register is outside its frame') }
				unsafe {
					mut values := &Value(frame.values.data)
					values[destination] = value
				}
				continue
			}
		} else if executable.parameter_in_register(index) {
			value := if index < arguments.len { arguments[index] } else { js_undefined() }
			for binding in executable.function_register_bindings {
				if binding.parameter_index == index { frame.values[executable.local_index_base + binding.slot] = value }
			}
			continue
		}
		if simple_parameters && use_direct_call_bindings() && parameter.binding is IdentifierBinding {
			name := parameter.binding.identifier.name
			value := if index < arguments.len { arguments[index] } else { js_undefined() }
			environment.initialize_call_parameter(mut vm, name, value)!
			continue
		}
		for name in parameter_bound_names(parameter) {
			if !environment.has_binding_named(name) { environment.create_mutable_binding(mut vm, name, false)! }
			if simple_parameters {
				value := if index < arguments.len { arguments[index] } else { js_undefined() }
				binding_index := environment.find_binding_index(name)
				if environment.bindings[binding_index].initialized { environment.set_mutable_binding(mut vm, name, value, false)! }
				else { environment.initialize_binding(mut vm, name, value, .normal)! }
			}
		}
	}
}

fn (mut function ECMAScriptFunction) internal_construct(mut vm VM, arguments []Value, new_target &Object) !&Object {
	prototype := get_prototype_from_constructor(mut vm, new_target, fn (realm &Realm) &Object { return realm.object_prototype_record() })!
	mut object := Object.create(function.realm_, prototype)
	// A constructor's instances usually end with the same properties.
	object.reserve_properties(function.constructed_properties)
	value := function.call_with_new_target(mut vm, Value.from_object(object), arguments, Value.from_object(new_target), none)!
	function.constructed_properties = u32(object.properties.len)
	return if value.is_object() { value.as_object() } else { object }
}
