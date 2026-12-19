module libjs

import os
import platform

const recheck_binding_plans = os.getenv('VOX_LIBJS_RECHECK_BINDING_PLANS') == '1'
const direct_binding_hop = os.getenv('VOX_LIBJS_DIRECT_BINDING_HOP') != '0'
const borrow_declarative_scopes = os.getenv('VOX_LIBJS_BORROW_DECLARATIVE_SCOPES') != '0'
const direct_hinted_import_reads = os.getenv('VOX_LIBJS_DIRECT_HINTED_IMPORT_READS') != '0'
const compact_binding_hint_scope_walk = os.getenv('VOX_LIBJS_COMPACT_BINDING_HINT_SCOPE_WALK') != '0'

$if test {
	__global native_binding_reads_disabled bool
	__global native_binding_hints_disabled bool
	__global native_scoped_binding_reads_disabled bool
	pub fn set_native_binding_reads_for_testing(enabled bool) { native_binding_reads_disabled = !enabled }
	fn set_native_binding_hints_for_testing(enabled bool) { native_binding_hints_disabled = !enabled }
	fn set_native_scoped_binding_reads_for_testing(enabled bool) { native_scoped_binding_reads_disabled = !enabled }
}

// The entry path separately verifies compiler ownership before calling this.
fn use_native_binding_reads() bool {
	$if test { if native_binding_reads_disabled { return false } }
	return use_native_dynamic_dispatch() && use_fast_binding_reads()
		&& use_compact_reference_reads() && use_direct_declarative_reads()
}

@[inline]
fn native_binding_callback(compiler_owned bool, diagnostics bool) voidptr {
	if !compiler_owned || !use_native_binding_reads() { return unsafe { nil } }
	if recheck_binding_plans || checked_interpreter_operands { return voidptr(native_binding_read) }
	if diagnostics { return voidptr(native_owned_binding_read_diagnostics) }
	return voidptr(native_owned_binding_read)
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

// The bulk tier shares the successful read, destination writes and budget
// accounting. A rejected read leaves the original bytecode PC to the VM.
const native_bulk_binding_helpers = 'static int binding_step(void *state,const uint32_t *plan,NV *v,uint64_t *budget,uint8_t limited,uint64_t *fast_steps) {
 if(limited && !*budget) return 0;
 NV result;
 if(!binding_read(state,(void*)plan,v,&result)) return 0;
 ${native_fast_budget_check}
 v[plan[2]]=result;
 if(plan[4]) v[plan[3]]=(NV){0};
 return 1;
}'

fn native_binding_plan(instruction Instruction, executable &Executable, pc u32) ?[5]u32 {
	if instruction.op !in [.get_binding, .get_callee_and_this] { return none }
	dst := instruction.dst.slot(executable, 0, true) or { return none }
	callee := instruction.op == .get_callee_and_this
	receiver := if callee {
		instruction.rhs.slot(executable, 0, true) or { return none }
	} else { u32(0) }
	return [pc, instruction.identifier, dst, receiver, u32(callee)]!
}

fn native_binding_instruction(instruction Instruction, executable &Executable, pc u32, fast_compile bool) string {
	words := native_binding_plan(instruction, executable, pc) or { return '' }
	plan := '${words[0]},${words[1]},${words[2]},${words[3]},${words[4]}'
	if fast_compile {
		return '{ static const uint32_t plan[]={${plan}}; if(!binding_step(state,plan,v,budget,limited,fast_steps)) goto SLOW; }'
	}
	store_receiver := if words[4] != 0 { 'v[${words[3]}]=(NV){0};' } else { '' }
	return '{ static const uint32_t plan[]={${plan}}; NV result; if(!binding_read(state,(void*)plan,v,&result)) goto SLOW; BUDGET v[${words[2]}]=result; ${store_receiver} }'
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
	return native_binding_read_at(mut vm, executable, frame, plan, output)
}

// Only a compiler-owned invocation installs this callback. Compilation and
// entry validation already bounded the instruction, identifier and destination
// slots. A callback may still have exposed or replaced the running frame.
fn native_owned_binding_read(opaque voidptr, opaque_plan voidptr, values voidptr, output voidptr) u8 {
	invocation := unsafe { &NativeInvocation(opaque) }
	mut vm := invocation.vm
	frame := vm.current_context()
	if frame.exposed || frame.values.data != values { return 0 }
	plan := unsafe { &u32(opaque_plan) }
	executable := invocation.executable
	// Diagnostics invocations carry an activity record and count every read
	// on the general path. Keep the general path's large frame out of the
	// lean read.
	if invocation.activity == unsafe { nil } {
		pc := unsafe { plan[0] }
		scope := unsafe { (&Instruction(executable.instructions.data))[pc].target }
		if scope == static_binding_scope {
			if native_lean_binding_read(executable, frame, pc, plan, output) { return 1 }
		} else if scope == global_binding_scope {
			if native_lean_global_read(vm, executable, frame, plan, output) { return 1 }
		}
	}
	return native_general_binding_read(mut vm, executable, frame, plan, output)
}

@[noinline]
fn native_general_binding_read(mut vm VM, executable &Executable, frame &ExecutionContext, plan &u32, output voidptr) u8 {
	return native_binding_read_at(mut vm, executable, frame, plan, output)
}

fn native_owned_binding_read_diagnostics(opaque voidptr, opaque_plan voidptr, values voidptr, output voidptr) u8 {
	read := native_owned_binding_read(opaque, opaque_plan, values, output)
	if read != 0 {
		invocation := unsafe { &NativeInvocation(opaque) }
		mut vm := invocation.vm
		if mut tier := vm.native_tier {
			tier.activity.native_owned_binding_steps++
		}
	}
	return read
}

@[inline]
fn native_binding_read_at(mut vm VM, executable &Executable, frame &ExecutionContext, plan &u32, output voidptr) u8 {
	pc := unsafe { plan[0] }
	name := unsafe { &Utf16String(executable.identifier_table.data) + plan[1] }
	scope := unsafe { (&Instruction(executable.instructions.data))[pc].target }
	if scope == global_binding_scope && use_native_scoped_binding_reads() {
		global := vm.running_global_environment() or { return 0 }
		if uses_global_read_sites() {
			if global is GlobalEnvironment {
				if cached := vm.cached_global_read(plan, executable, name, global) {
					vm.record_native_binding_read(false, false)
					if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.native_global_binding_steps++ } }
					unsafe { *(&Value(output)) = cached }
					return 1
				}
			}
		}
		value := vm.own_global_data_binding(global, *name) or { return 0 }
		if uses_global_read_sites() {
			if global is GlobalEnvironment { vm.remember_global_read(plan, executable, name, global) }
		}
		if value.is_special_empty_value() { return 0 }
		vm.record_native_binding_read(false, false)
		if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.native_global_binding_steps++ } }
		unsafe { *(&Value(output)) = value }
		return 1
	}
	mut coordinate := unsafe { &u32(nil) }
	mut use_hint := true
	$if test { use_hint = !native_binding_hints_disabled }
	if use_hint && scope == static_binding_scope {
		coordinate = executable.binding_hint(pc)
	}
	value := vm.native_binding_value(name, coordinate, frame.lexical_environment)
	if value.is_special_empty_value() { return 0 }
	unsafe { *(&Value(output)) = value }
	return 1
}

@[inline]
fn use_native_scoped_binding_reads() bool {
	$if test { return !native_scoped_binding_reads_disabled }
	return true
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
// The internal empty value requests fallback. A binding can hold undefined.
fn (mut vm VM) native_binding_value(name &Utf16String, coordinate &u32, start ?Environment) Value {
	if coordinate != unsafe { nil } {
		hint := unsafe { *coordinate }
		if hint != no_binding_hint {
			binding := vm.hinted_binding_slot[NativeInvocation](start, hint, name)
			if binding != unsafe { nil } {
				return vm.native_binding_slot_value(binding, true)
			}
		}
	}
	mut environment := start
	mut hops := u32(0)
	for {
		current := environment or { return js_special_empty_value() }
		declarative := native_declarative_binding_environment(current)
		if declarative != unsafe { nil } {
			index := declarative.find_binding_index(*name)
			if index >= 0 {
				binding := unsafe { &DeclarativeBinding(declarative.bindings.data) + index }
				if !binding.initialized || binding.value.is_special_empty_value() { return js_special_empty_value() }
				record_binding_coordinate(coordinate, true, hops, index)
				vm.record_native_binding_read(true, false)
				return binding.value
			}
		} else if current is ModuleEnvironment {
			if !use_native_scoped_binding_reads() { return js_special_empty_value() }
			local := current.DeclarativeEnvironment.find_binding_index(*name)
			if local >= 0 {
				binding := unsafe { &DeclarativeBinding(current.DeclarativeEnvironment.bindings.data) + local }
				value := vm.native_module_binding_slot_value(binding)
				if value.is_special_empty_value() { return value }
				if u32(local) < module_import_hint { record_binding_coordinate(coordinate, true, hops, local) }
				return value
			}
			position := current.find_import_binding(*name)
			if position >= 0 {
				binding := current.native_import_binding(position)
				value := vm.native_module_binding_slot_value(binding)
				if value.is_special_empty_value() { return value }
				if u32(position) < module_import_hint {
					record_binding_coordinate(coordinate, true, hops, int(u32(position) | module_import_hint))
				}
				return value
			}
		} else if current is GlobalEnvironment {
			value := vm.own_global_data_binding(current, *name) or { return js_special_empty_value() }
			if value.is_special_empty_value() { return value }
			vm.record_native_binding_read(false, false)
			return value
		} else { return js_special_empty_value() }
		environment = current.outer_environment()
		hops++
	}
	return js_special_empty_value()
}

@[inline]
fn (mut vm VM) native_binding_slot_value(binding &DeclarativeBinding, hinted bool) Value {
	if binding == unsafe { nil } || !binding.initialized || binding.value.is_special_empty_value() {
		return js_special_empty_value()
	}
	vm.record_native_binding_read(true, hinted)
	return binding.value
}

@[inline]
fn (mut vm VM) native_module_binding_slot_value(binding &DeclarativeBinding) Value {
	value := vm.native_binding_slot_value(binding, false)
	if !value.is_special_empty_value() {
		if mut tier := vm.native_tier { if tier.diagnostics { tier.activity.native_module_binding_steps++ } }
	}
	return value
}

@[inline]
fn native_declarative_binding_environment(environment Environment) &DeclarativeEnvironment {
	if !borrow_declarative_scopes { return native_copied_declarative_binding_environment(environment) }
	// Check the concrete record before projecting its embedded declarative
	// state. Taking the address through V's interface smart cast boxes a copy
	// of the interface even though this lookup only borrows the live record.
	address := environment_identity(environment)
	if address == unsafe { nil } { return unsafe { platform.null_reference[DeclarativeEnvironment]() } }
	if environment is FunctionEnvironment {
		return unsafe { &DeclarativeEnvironment(&u8(address) + __offsetof(FunctionEnvironment, DeclarativeEnvironment)) }
	}
	if environment is DeclarativeEnvironment { return unsafe { &DeclarativeEnvironment(address) } }
	return unsafe { platform.null_reference[DeclarativeEnvironment]() }
}

fn native_copied_declarative_binding_environment(environment Environment) &DeclarativeEnvironment {
	if environment is FunctionEnvironment { return &environment.DeclarativeEnvironment }
	if environment is DeclarativeEnvironment { return environment }
	return unsafe { platform.null_reference[DeclarativeEnvironment]() }
}

// Specialize the shared walk so native and interpreter reads keep their own
// eligibility and diagnostics without a mode branch on each lookup.
fn (mut vm VM) hinted_binding_slot[T](start ?Environment, coordinate u32, name &Utf16String) &DeclarativeBinding {
	hops := coordinate >> 24
	target := if compact_binding_hint_scope_walk {
		mut scope := start or { return unsafe { nil } }
		// Carry the live concrete scope between hops. A missing outer
		// record or a lookup hook immediately takes the normal lookup.
		for _ in 0 .. hops {
			declarative := native_declarative_binding_environment(scope)
			if declarative == unsafe { nil } { return unsafe { nil } }
			scope = declarative.outer or { return unsafe { nil } }
		}
		scope
	} else {
		vm.hinted_binding_target[T](start, hops) or { return unsafe { nil } }
	}
	$if T is NativeInvocation {
		if compact_binding_hint_scope_walk && hops == 1 && direct_binding_hop {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.native_direct_binding_hops++ }
			}
		}
	}
	return vm.hinted_binding_slot_in_scope[T](target, coordinate & binding_hint_index_mask, name)
}

@[inline]
fn (mut vm VM) hinted_binding_target[T](start ?Environment, hops u32) ?Environment {
	mut environment := start
	// A captured binding or module member often sits immediately outside
	// the running scope. Load that live outer directly after checking that
	// the first record has no lookup hooks.
	if hops == 1 && direct_binding_hop {
		inner := environment or { return none }
		if inner is FunctionEnvironment {
			environment = inner.DeclarativeEnvironment.EnvironmentBase.outer
		} else if inner is DeclarativeEnvironment {
			environment = inner.EnvironmentBase.outer
		} else {
			return none
		}
		$if T is NativeInvocation {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.native_direct_binding_hops++ }
			}
		}
	} else {
		for _ in 0 .. hops {
			ancestor := environment or { return none }
			declarative := native_declarative_binding_environment(ancestor)
			// Lookup hooks always go through the ordinary VM.
			if declarative == unsafe { nil } { return none }
			environment = declarative.outer
		}
	}
	return environment
}

@[inline]
fn (mut vm VM) hinted_binding_slot_in_scope[T](target Environment, index u32, name &Utf16String) &DeclarativeBinding {
	declarative := native_declarative_binding_environment(target)
	if declarative != unsafe { nil } { return declarative.hinted_binding(int(index), name) }
	// The module lookup borrows the environment itself. Taking the embedded
	// record's address through the smart cast makes V box the scope reference.
	address := environment_identity(target)
	allow_module := $if T is NativeInvocation { use_native_scoped_binding_reads() } $else { true }
	if allow_module && target is ModuleEnvironment {
		module_scope := unsafe { &ModuleEnvironment(address) }
		is_import := index & module_import_hint != 0
		binding := if !is_import {
			module_scope.DeclarativeEnvironment.hinted_binding(int(index), name)
		} else if direct_hinted_import_reads {
			module_scope.native_hinted_import_binding(index, name)
		} else if module_scope.hinted_binding_matches(index, name) {
			module_scope.native_import_binding(int(index & module_import_position_mask))
		} else { unsafe { &DeclarativeBinding(nil) } }
		$if T is NativeInvocation {
			if mut tier := vm.native_tier {
				if tier.diagnostics && binding != unsafe { nil } && binding.initialized
					&& !binding.value.is_special_empty_value() {
					tier.activity.native_module_binding_steps++
					if direct_hinted_import_reads && is_import { tier.activity.native_direct_hinted_import_steps++ }
				}
			}
		}
		return binding
	}
	return unsafe { nil }
}
