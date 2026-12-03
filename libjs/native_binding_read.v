module libjs

$if test {
	__global native_binding_reads_disabled bool
	__global native_binding_hints_disabled bool
	pub fn set_native_binding_reads_for_testing(enabled bool) { native_binding_reads_disabled = !enabled }
	fn set_native_binding_hints_for_testing(enabled bool) { native_binding_hints_disabled = !enabled }
}

// The entry path separately verifies compiler ownership before calling this.
fn use_native_binding_reads() bool {
	$if test { if native_binding_reads_disabled { return false } }
	return use_native_dynamic_dispatch() && use_fast_binding_reads()
		&& use_compact_reference_reads() && use_direct_declarative_reads()
}

fn native_binding_helpers() string {
	sample := NativeInvocation{ vm: unsafe { nil }, executable: unsafe { nil } }
	offset := uint(&sample.binding_read_step) - uint(&sample)
	return 'typedef uint8_t (*BindingRead)(void*,void*,void*,void*);
static int binding_read(void *state,void *plan,void *values,NV *out) {
 BindingRead fn; memcpy(&fn,(char*)state+${offset},sizeof(fn));
 return fn && fn(state,plan,values,out);
}'
}

fn native_binding_instruction(instruction Instruction, executable &Executable, pc u32) string {
	if instruction.op !in [.get_binding, .get_callee_and_this] { return '' }
	dst := instruction.dst.slot(executable, 0, true) or { return '' }
	receiver := if instruction.op == .get_callee_and_this {
		instruction.rhs.slot(executable, 0, true) or { return '' }
	} else { u32(0) }
	callee := instruction.op == .get_callee_and_this
	store_receiver := if callee { 'v[${receiver}]=(NV){0};' } else { '' }
	return '{ static const uint32_t plan[]={${pc},${instruction.identifier},${dst},${receiver},${int(callee)}}; NV result; if(!binding_read(state,(void*)plan,v,&result)) goto SLOW; BUDGET v[${dst}]=result; ${store_receiver} }'
}

fn native_binding_read(opaque voidptr, opaque_plan voidptr, values voidptr, output voidptr) u8 {
	invocation := unsafe { &NativeInvocation(opaque) }
	if invocation.binding_read_step == unsafe { nil } { return 0 }
	plan := unsafe { &u32(opaque_plan) }
	executable := invocation.executable
	mut vm := invocation.vm
	frame := vm.current_context()
	if frame.exposed || frame.values.data != values { return 0 }
	if unsafe { plan[0] >= u32(executable.instructions.len) || plan[1] >= u32(executable.identifier_table.len)
		|| plan[2] >= u32(frame.values.len) || (plan[4] != 0 && plan[3] >= u32(frame.values.len)) } { return 0 }
	pc := unsafe { plan[0] }
	name := unsafe { &Utf16String(executable.identifier_table.data) + plan[1] }
	mut coordinate := unsafe { &u32(nil) }
	mut use_hint := true
	$if test { use_hint = !native_binding_hints_disabled }
	if use_hint && unsafe { (&Instruction(executable.instructions.data))[pc].target } == static_binding_scope {
		coordinate = executable.binding_hint(pc)
	}
	value := vm.native_binding_value(name, coordinate, frame.lexical_environment) or { return 0 }
	unsafe { *(&Value(output)) = value }
	return 1
}

fn (mut vm VM) record_native_binding_read(declarative bool, hinted bool) {
	if mut tier := vm.native_tier {
		if tier.diagnostics {
			tier.activity.native_binding_steps++
			tier.activity.compact_reference_reads++
			if declarative { tier.activity.direct_declarative_binding_reads++ }
			if hinted { tier.activity.native_binding_hint_hits++ }
		}
	}
}

// Concrete lexical records and ordinary own global data have no lookup hooks.
// With, proxies, host records, accessors, TDZ and missing names fall back before
// invoking author code. C charges a successful lookup exactly once; its zero-
// budget check runs before this callback.
fn (mut vm VM) native_binding_value(name &Utf16String, coordinate &u32, start ?Environment) ?Value {
	if coordinate != unsafe { nil } {
		hint := unsafe { *coordinate }
		if hint != no_binding_hint {
			binding := native_hinted_binding(start, hint, name)
			if binding != unsafe { nil } {
				if !binding.initialized || binding.value.is_special_empty_value() { return none }
				vm.record_native_binding_read(true, true)
				return binding.value
			}
		}
	}
	mut environment := start
	mut hops := u32(0)
	for {
		current := environment or { return none }
		declarative := native_declarative_binding_environment(current)
		if declarative != unsafe { nil } {
			index := declarative.find_binding_index(*name)
			if index >= 0 {
				binding := unsafe { &DeclarativeBinding(declarative.bindings.data) + index }
				if !binding.initialized || binding.value.is_special_empty_value() { return none }
				record_binding_coordinate(coordinate, true, hops, index)
				vm.record_native_binding_read(true, false)
				return binding.value
			}
		} else if current is GlobalEnvironment {
			value := vm.own_global_data_binding(current, *name) or { return none }
			if value.is_special_empty_value() { return none }
			vm.record_native_binding_read(false, false)
			return value
		} else { return none }
		environment = current.outer_environment()
		hops++
	}
	return none
}

@[inline]
fn native_declarative_binding_environment(environment Environment) &DeclarativeEnvironment {
	if environment is FunctionEnvironment { return &environment.DeclarativeEnvironment }
	if environment is DeclarativeEnvironment { return environment }
	return unsafe { nil }
}

fn native_hinted_binding(start ?Environment, coordinate u32, name &Utf16String) &DeclarativeBinding {
	mut environment := start
	hops := coordinate >> 24
	for depth in 0 .. hops + 1 {
		current := environment or { return unsafe { nil } }
		declarative := native_declarative_binding_environment(current)
		// Native binding reads must leave a chain that could have lookup hooks
		// to the ordinary VM, even when a cached coordinate reaches beyond it.
		if declarative == unsafe { nil } { return unsafe { nil } }
		if depth == hops {
			return declarative.hinted_binding(int(coordinate & binding_hint_index_mask), name)
		}
		environment = current.outer_environment()
	}
	return unsafe { nil }
}
