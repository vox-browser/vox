module libjs

import os
import platform

// A binding read whose identifier no direct eval can shadow (scope analysis
// leaves is_inside_scope_with_eval unset) sees the same chain of declarative
// environments on every execution: static nesting fixes their order and
// their binding lists. The instruction carries this mark in `target` and
// remembers where it found the binding (environment hops and binding index).
// A later read walks that many environments and checks the binding's name
// at that index; a `with` object, the global environment or a mismatch take
// the ordinary lookup, which only records chains of declarative environments.
const static_binding_scope = u32(1)
const use_typeof_binding_hints = os.getenv('VOX_LIBJS_TYPEOF_BINDING_HINTS') != '0'
// An identifier declared in no enclosing scope (and no eval) resolves in the
// realm's global environment: its lexical declarations, then the global
// object. Such reads start there instead of walking every environment.
const global_binding_scope = u32(2)
const no_instruction_hint = u32(0xffffffff)
const no_binding_hint = no_instruction_hint
const binding_hint_index_mask = u32(0xffffff)
const scan_instruction_hints = os.getenv('VOX_LIBJS_SCAN_INSTRUCTION_HINTS') == '1'
const inline_binding_hint_slots = os.getenv('VOX_LIBJS_INLINE_BINDING_HINT_SLOTS') == '1'

// Per-instruction hints are fixed-size integer arrays for the lifetime of
// this instruction stream. Keep their backing bytes out of the GC mark scan.
fn new_instruction_hints(count int) []u32 {
	if count == 0 { return []u32{} }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if scan_instruction_hints { return []u32{len: count, init: no_instruction_hint} }
	size := count * int(sizeof(u32))
	unsafe {
		data := malloc_noscan(size)
		vmemset(data, 0xff, size)
		return array{data: data, len: count, cap: count, element_size: int(sizeof(u32)),
			flags: .nogrow}
	}
}

@[inline]
fn (executable &Executable) binding_hint(pc u32) &u32 {
	if executable.binding_hints.len != executable.instructions.len { executable.allocate_binding_hints() }
	// run_executable() dispatches only instructions inside the stream.
	return unsafe { &u32(executable.binding_hints.data) + pc }
}

fn (executable &Executable) allocate_binding_hints() {
	mut owner := unsafe { &Executable(executable) }
	owner.binding_hints = new_instruction_hints(executable.instructions.len)
}

@[inline]
fn record_binding_coordinate(coordinate &u32, declarative_path bool, hops u32, index int) {
	if coordinate == unsafe { nil } || !declarative_path || hops > 254 || index < 0
		|| u32(index) > binding_hint_index_mask {
		return
	}
	unsafe {
		*coordinate = (hops << 24) | u32(index)
	}
}

@[inline]
fn (environment &DeclarativeEnvironment) hinted_binding(index int, name &Utf16String) &DeclarativeBinding {
	if !inline_binding_hint_slots { return environment.hinted_binding_reference(index, name) }
	return environment.check_hinted_binding_slot(index, name)
}

@[noinline]
fn (environment &DeclarativeEnvironment) hinted_binding_reference(index int, name &Utf16String) &DeclarativeBinding {
	return environment.check_hinted_binding_slot(index, name)
}

@[inline]
fn (environment &DeclarativeEnvironment) check_hinted_binding_slot(index int, name &Utf16String) &DeclarativeBinding {
	if u64(index) >= u64(environment.bindings.len) { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	binding := unsafe { &DeclarativeBinding(environment.bindings.data) + index }
	// Deleted bindings keep their slots (declarative_environment.v).
	if binding.deleted || binding.name.count != name.count { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	if voidptr(binding.name.units) == voidptr(name.units) { return binding }
	return match_distinct_hinted_binding_name(binding, name)
}

@[noinline]
fn match_distinct_hinted_binding_name(slot &DeclarativeBinding, name &Utf16String) &DeclarativeBinding {
	mut binding := unsafe { &DeclarativeBinding(slot) }
	if !utf16_spans_equal(binding.name.units, name.units, name.count) { return unsafe { platform.null_reference[DeclarativeBinding]() } }
	// Equal code units: let the binding share the identifier's storage so the
	// next check from this site matches by pointer. Plain code-unit strings
	// only; the name's value is unchanged.
	if binding.name.storage_ == unsafe { nil } && name.storage_ == unsafe { nil } {
		binding.name = *name
	}
	return binding
}

@[inline]
fn (environment &DeclarativeEnvironment) hinted_binding_matches(index int, name &Utf16String) bool {
	return environment.hinted_binding(index, name) != unsafe { nil }
}

// The running realm's global environment, which ends every scope chain.
fn (vm &VM) running_global_environment() ?Environment {
	realm := vm.current_context().realm or { return none }
	global := realm.global_environment or { return none }
	return Environment(global)
}
