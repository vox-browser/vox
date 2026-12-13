module libjs

import os

// A compiled read of a lexical binding whose site has learned its scope hint:
// walk the hinted hops through plain declarative scopes and load the slot,
// without the general path's diagnostics and global/unhinted handling. Any
// mismatch (no hint yet, a scope with lookup hooks, a renamed or uninitialized
// slot) leaves the read to native_binding_read_at().
// VOX_LIBJS_LEAN_BINDING_READS=0 sends every read through the general path.
const lean_binding_reads = os.getenv('VOX_LIBJS_LEAN_BINDING_READS') != '0'

$if test {
	__global lean_binding_reads_for_test u64
}

@[inline]
fn native_lean_binding_read(executable &Executable, frame &ExecutionContext, pc u32, plan &u32, output voidptr) bool {
	if !lean_binding_reads || !compact_binding_hint_scope_walk { return false }
	$if test {
		if native_binding_hints_disabled || native_scoped_binding_reads_disabled { return false }
	}
	// The caller checked the static scope. The hint table exists once a slow
	// read at any site recorded a coordinate.
	if executable.binding_hints.len != executable.instructions.len { return false }
	hint := unsafe { (&u32(executable.binding_hints.data))[pc] }
	if hint == no_binding_hint { return false }
	mut scope := frame.lexical_environment or { return false }
	for _ in 0 .. hint >> 24 {
		declarative := native_declarative_binding_environment(scope)
		if declarative == unsafe { nil } { return false }
		scope = declarative.outer or { return false }
	}
	target := scope
	name := unsafe { &Utf16String(executable.identifier_table.data) + plan[1] }
	index := hint & binding_hint_index_mask
	declarative := native_declarative_binding_environment(target)
	binding := if declarative != unsafe { nil } {
		declarative.check_hinted_binding_slot(int(index), name)
	} else if target is ModuleEnvironment {
		module_scope := unsafe { &ModuleEnvironment(environment_identity(target)) }
		if index & module_import_hint == 0 {
			module_scope.DeclarativeEnvironment.check_hinted_binding_slot(int(index), name)
		} else if direct_hinted_import_reads {
			module_scope.native_hinted_import_binding(index, name)
		} else { return false }
	} else { return false }
	if binding == unsafe { nil } || !binding.initialized || u64(binding.value.bits) == value_empty_bits {
		return false
	}
	$if test { lean_binding_reads_for_test++ }
	unsafe { *(&Value(output)) = binding.value }
	return true
}

// A global read whose site cache (global_read_sites.v) still names the same
// own data property of the running realm's global object.
@[inline]
fn native_lean_global_read(vm &VM, executable &Executable, frame &ExecutionContext, plan &u32, output voidptr) bool {
	if !lean_binding_reads || !uses_global_read_sites() || vm.global_read_sites.len == 0 { return false }
	$if test {
		if native_scoped_binding_reads_disabled { return false }
	}
	realm := frame.realm or { return false }
	global := realm.global_environment or { return false }
	name := unsafe { &Utf16String(executable.identifier_table.data) + plan[1] }
	value := vm.cached_global_read(plan, executable, name, global) or { return false }
	$if test { lean_binding_reads_for_test++ }
	unsafe { *(&Value(output)) = value }
	return true
}
