module libjs

import os

const fast_call_argument_access = os.getenv('VOX_LIBJS_FAST_CALL_ARGUMENT_ACCESS') != '0'
const bulk_initialized_frame_copy = os.getenv('VOX_LIBJS_BULK_INITIALIZED_FRAME_COPY') != '0'

// Translated from LibJS/Runtime/ExecutionContext.{h,cpp}. Upstream places the
// value tail directly after the record in memory; here `values` holds the same
// [registers | locals | constants | arguments] layout.

pub enum ScriptOrModuleKind {
	empty
	script
	module
}

union ScriptOrModulePayload {
	// A voidptr permits an all-zero empty payload without an explicit
	// reference default overwriting the module member during initialization.
	script voidptr
	module_record Module
}

// ScriptOrModule = Variant<Empty, GC::Ref<Script>, GC::Ref<Module>>.
// Frames and closures carry this by value. Only the selected reference is live.
pub struct ScriptOrModule {
	payload ScriptOrModulePayload
pub:
	kind ScriptOrModuleKind = .empty
}

pub fn ScriptOrModule.from_script(script &Script) ScriptOrModule {
	// A union literal must also initialize the interface member. Write the
	// script reference into the zero payload of the record instead.
	mut result := ScriptOrModule{
		kind: .script
	}
	unsafe {
		*(&voidptr(&result.payload)) = voidptr(script)
	}
	return result
}

pub fn ScriptOrModule.from_module(module_record Module) ScriptOrModule {
	return ScriptOrModule{
		kind: .module
		payload: ScriptOrModulePayload{module_record: module_record}
	}
}

pub fn (script_or_module ScriptOrModule) is_empty() bool {
	return script_or_module.kind == .empty
}

pub fn (script_or_module ScriptOrModule) script() ?&Script {
	if script_or_module.kind != .script { return none }
	script := unsafe { &Script(script_or_module.payload.script) }
	if script == unsafe { nil } { return none }
	return script
}

pub fn (script_or_module ScriptOrModule) module_record() ?Module {
	if script_or_module.kind != .module { return none }
	module_record := unsafe { script_or_module.payload.module_record }
	if module_identity(module_record) == unsafe { nil } { return none }
	return module_record
}

pub fn (script_or_module ScriptOrModule) filename() string {
	return match script_or_module.kind {
		.empty { '' }
		.script { (script_or_module.script() or { panic('script record missing') }).filename }
		.module { (script_or_module.module_record() or { panic('module record missing') }).filename() }
	}
}

// LibJS/Bytecode/Register.h
pub const register_accumulator = u32(0)
pub const register_exception = u32(1)
pub const register_this_value = u32(2)
pub const register_return_value = u32(3)
pub const register_saved_lexical_environment = u32(4)
pub const reserved_register_count = u32(5)

// UINT32_MAX means "no continuation" (generator is done).
pub const no_yield_continuation = u32(0xFFFFFFFF)

// 9.4 Execution Contexts, https://tc39.es/ecma262/#sec-execution-contexts
@[heap]
pub struct ExecutionContext {
pub mut:
	function            ?FunctionObject     // [[Function]]
	realm               ?&Realm             // [[Realm]]
	script_or_module    ScriptOrModule      // [[ScriptOrModule]]
	lexical_environment ?Environment        // [[LexicalEnvironment]]
	variable_environment ?Environment       // [[VariableEnvironment]]
	private_environment ?&PrivateEnvironment // [[PrivateEnvironment]]

	frame_id        u64
	program_counter u32
	lexical_scope_depth u32

	// https://html.spec.whatwg.org/multipage/webappapis.html#skip-when-determining-incumbent-counter
	skip_when_determining_incumbent_counter u32

	// Non-standard: generators and async generators report yield/await state to
	// the caller without allocating a GC cell.
	yield_continuation             u32 = no_yield_continuation
	yield_is_await                 bool
	yield_value_is_iterator_result bool
	caller_is_construct            bool
	frame_initialized              bool
	async_execution ?&AsyncExecution
	async_resuming bool
	async_resume_value Value
	async_resume_rejected bool
	generator_execution ?&GeneratorExecution
	generator_resuming bool
	generator_resume_kind GeneratorResumeKind
	generator_resume_value Value

	this_value ?Value
	executable ?&Executable

	// Non-standard: inline frame linkage for the bytecode interpreter. Only
	// inline JS-to-JS calls use these fields.
	caller_frame          ?&ExecutionContext
	passed_argument_count u32
	caller_return_pc      u32
	caller_dst_raw        u32

	// [registers | locals | constants | arguments]
	values         []Value
	argument_count u32

	// InterpreterStack bookkeeping: the byte offset of this frame on the stack.
	stack_offset    uint
	stack_allocated bool
mut:
	cached_call_environment ?&FunctionEnvironment
	call_environment ?&FunctionEnvironment
	reusable bool
	exposed bool
	// HeldConstants (context_reuse.v): the executable constants still in this
	// frame's value storage and where, so a pooled frame reused by the same
	// body neither clears nor copies them again.
	held HeldConstants
}

fn (mut context ExecutionContext) leave_lexical_scope() ! {
	environment := context.lexical_environment or { return error('Frame has no lexical environment') }
	if environment is ObjectEnvironment {
		if !environment.is_with_environment() || context.lexical_scope_depth == 0 {
			return error('Cannot leave a non-block environment')
		}
	} else if !environment.is_declarative_environment() || environment.is_function_environment() {
		return error('Cannot leave a non-block environment')
	}
	if environment is DeclarativeEnvironment {
		if environment.restores_private_environment { context.private_environment = environment.outer_private_environment }
	}
	context.lexical_environment = environment.outer_environment()
	if context.lexical_scope_depth > 0 { context.lexical_scope_depth-- }
}

pub fn ExecutionContext.create(registers_and_locals_count u32, constants []Value, arguments_count u32) &ExecutionContext {
	mut context := &ExecutionContext{}
	context.initialize_values(registers_and_locals_count, constants, arguments_count, [])
	return context
}

// A fresh record and an empty record from the pool start with the same
// defaults. Only the value buffer, argument count and constant span vary.
fn (mut context ExecutionContext) initialize_values(registers_and_locals_count u32, constants []Value, arguments_count u32, recycled []Value) {
	total := u64(registers_and_locals_count) + u64(constants.len) + u64(arguments_count)
	if total > u64(0xFFFFFFFF) {
		panic('ExecutionContext.create: value tail overflows u32')
	}
	// A recycled buffer is reused in place.
	mut values := unsafe { recycled }
	if recycled.data == unsafe { nil } {
		values = []Value{len: int(total), cap: context_value_capacity(int(total))}
	}
	// NB: Enter initializes the remaining registers and locals; the reserved
	//     registers start out as the special empty value.
	reserved := if registers_and_locals_count < reserved_register_count {
		registers_and_locals_count
	} else {
		reserved_register_count
	}
	empty := js_special_empty_value()
	if use_direct_context_initialization() && reserved > 0 && u64(values.len) >= total {
		// Preserve the ordinary first write's array storage check before
		// using the already bounded register and constant spans.
		values[0] = empty
		unsafe {
			mut data := &Value(values.data)
			for index in 1 .. int(reserved) { data[index] = empty }
		}
		copy_frame_constants(values, registers_and_locals_count, constants)
	} else {
		for index in 0 .. int(reserved) { values[index] = empty }
		for index, constant in constants { values[int(registers_and_locals_count) + index] = constant }
	}
	context.values = values
	context.argument_count = arguments_count
	context.held = HeldConstants{
		constants: constants.data
		start:     registers_and_locals_count
		count:     u32(constants.len)
		storage:   values.data
	}
}

pub fn (context &ExecutionContext) registers_and_constants_and_locals_and_arguments_count() u32 {
	return u32(context.values.len)
}

pub fn (context &ExecutionContext) argument(index u32) Value {
	if index >= context.argument_count {
		return js_undefined()
	}
	slot := context.arguments_offset() + int(index)
	if fast_call_argument_access && slot >= 0 && slot < context.values.len {
		return unsafe { (&Value(context.values.data))[slot] }
	}
	return context.values[slot]
}

fn (context &ExecutionContext) arguments_offset() int {
	return context.values.len - int(context.argument_count)
}

pub fn (context &ExecutionContext) arguments() []Value {
	expose_execution_context(context)
	return context.values[context.arguments_offset()..]
}

pub fn (mut context ExecutionContext) set_argument(index u32, value Value) {
	if index >= context.argument_count {
		panic('set_argument: index ${index} is out of range for ${context.argument_count} arguments')
	}
	context.values[context.arguments_offset() + int(index)] = value
}

pub fn (context &ExecutionContext) local_variables() []Value {
	expose_execution_context(context)
	executable := context.executable or { panic('local_variables() requires an executable') }
	start := int(executable.local_index_base)
	return context.values[start..start + executable.local_variable_names.len]
}

@[inline]
fn (context &ExecutionContext) uses_bulk_copy() bool {
	return bulk_initialized_frame_copy && context.frame_initialized
		&& u64(context.values.len) <= u64(0xFFFFFFFF)
		&& u64(context.argument_count) <= u64(context.values.len)
}

pub fn (context &ExecutionContext) copy() &ExecutionContext {
	expose_call_environment(context)
	// NB: The entire non-argument count is passed as registers_and_locals_count with 0 constants.
	non_argument_count := u32(context.values.len) - context.argument_count
	bulk_copy := context.uses_bulk_copy()
	mut duplicate := if bulk_copy {
		// Copy only the live values. The source can be an active frame backed
		// by a reusable buffer with spare capacity.
		count := context.values.len
		values := []Value{len: count, cap: context_value_capacity(count)}
		if count > 0 {
			unsafe { vmemcpy(values.data, context.values.data, count * int(sizeof(Value))) }
		}
		&ExecutionContext{values: values, argument_count: context.argument_count}
	} else {
		ExecutionContext.create(non_argument_count, []Value{}, context.argument_count)
	}
	duplicate.function = context.function
	duplicate.realm = context.realm
	duplicate.script_or_module = context.script_or_module
	duplicate.lexical_environment = context.lexical_environment
	duplicate.variable_environment = context.variable_environment
	duplicate.private_environment = context.private_environment
	duplicate.program_counter = context.program_counter
	duplicate.lexical_scope_depth = context.lexical_scope_depth
	duplicate.frame_id = context.frame_id
	duplicate.yield_continuation = context.yield_continuation
	duplicate.yield_is_await = context.yield_is_await
	duplicate.yield_value_is_iterator_result = context.yield_value_is_iterator_result
	duplicate.caller_is_construct = context.caller_is_construct
	duplicate.frame_initialized = context.frame_initialized
	duplicate.async_execution = context.async_execution
	duplicate.async_resuming = context.async_resuming
	duplicate.async_resume_value = context.async_resume_value
	duplicate.async_resume_rejected = context.async_resume_rejected
	duplicate.generator_execution = context.generator_execution
	duplicate.generator_resuming = context.generator_resuming
	duplicate.generator_resume_kind = context.generator_resume_kind
	duplicate.generator_resume_value = context.generator_resume_value
	duplicate.this_value = context.this_value
	duplicate.executable = context.executable
	duplicate.passed_argument_count = context.passed_argument_count
	if !bulk_copy {
		for index in 0 .. context.values.len {
			if !context.frame_initialized && index >= int(reserved_register_count)
				&& index < int(non_argument_count) {
				continue
			}
			duplicate.values[index] = context.values[index]
		}
	}
	return duplicate
}

// ExecutionContext::visit_edges: report the cells this frame keeps alive.
pub fn (context &ExecutionContext) visit_roots(mut roots HeapRoots) {
	expose_call_environment(context)
	if cached := context.cached_call_environment { expose_function_environment(cached); roots.add(voidptr(cached)) }
	roots.add_value(context.async_resume_value)
	if execution := context.async_execution { roots.add(voidptr(execution)) }
	if execution := context.generator_execution { roots.add(voidptr(execution)) }
	roots.add_value(context.generator_resume_value)
	if function := context.function {
		roots.add(function_object_identity(function))
	}
	if realm := context.realm {
		roots.add(voidptr(realm))
	}
	if environment := context.variable_environment {
		roots.add(environment_identity(environment))
	}
	if environment := context.lexical_environment {
		roots.add(environment_identity(environment))
	}
	if private_environment := context.private_environment {
		roots.add(voidptr(private_environment))
	}
	if this_value := context.this_value {
		roots.add_value(this_value)
	}
	if executable := context.executable {
		roots.add(voidptr(executable))
	}
	if context.frame_initialized {
		for value in context.values {
			roots.add_value(value)
		}
	} else {
		// NB: Call setup can trigger GC before Enter initializes the frame.
		//     Only the reserved registers and arguments are live at that point.
		non_argument_count := context.values.len - int(context.argument_count)
		live_registers := if non_argument_count < int(reserved_register_count) {
			non_argument_count
		} else {
			int(reserved_register_count)
		}
		for index in 0 .. live_registers {
			roots.add_value(context.values[index])
		}
		for index in 0 .. context.argument_count {
			roots.add_value(context.argument(index))
		}
	}
	if script := context.script_or_module.script() {
		roots.add(voidptr(script))
	}
	if module_record := context.script_or_module.module_record() {
		roots.add(module_identity(module_record))
	}
}
