// SPDX-License-Identifier: BSD-2-Clause
module libjs

// SharedFunctionInstanceData owns compiled function bodies upstream. This port
// keeps realm-local bodies beside the realm-neutral frontend, so constants and
// register layouts never leak across realms or source-location owners.
struct FunctionExecutableCacheEntry {
	executable        &Executable
	registers_enabled bool
	// A new executable for the same syntax can have another source location
	// or inferred name. Most records have just the inline entry.
mut:
	alternate &FunctionExecutableCacheEntry = unsafe { nil }
}

pub struct FunctionCompilationActivity {
pub mut:
	compiled u64
	reused   u64
	entries  u64
	// Layout totals for the same bodies counted by compiled.
	constant_slots u64
	instruction_rows u64
	lexical_declaration_walks_skipped u64
}

pub fn (realm &Realm) function_compilation_stats() FunctionCompilationActivity {
	return realm.function_compilation_activity
}

fn register_compilation_enabled() bool {
	$if test {
		return !register_bindings_disabled_for_test
	}
	return true
}

fn (function &ECMAScriptFunction) can_share_function_compilation() bool {
	// Field initializers embed their instance-specific property key in the
	// anonymous function's name operand, including unique Symbols.
	return !function.has_field_initializer_name && !function.data.is_field_initializer()
}

fn (function &ECMAScriptFunction) cached_function_compilation() ?&Executable {
	if !function.can_share_function_compilation() { return none }
	mut entry := function.realm_.function_executable_cache[voidptr(function.data)] or { return none }
	code := function.source.source_code or { return none }
	name := function.name_for_call_stack()
	registers_enabled := register_compilation_enabled()
	for {
		executable := entry.executable
		if stored_code := executable.source_code {
			if voidptr(stored_code) == voidptr(code) && executable.starting_line == function.source.starting_line
				&& entry.registers_enabled == registers_enabled && executable.name == name {
				mut realm := unsafe { &Realm(function.realm_) }
				realm.function_compilation_activity.reused++
				return executable
			}
		}
		if entry.alternate == unsafe { nil } { return none }
		entry = *entry.alternate
	}
}

fn (function &ECMAScriptFunction) remember_function_compilation(executable &Executable) {
	mut realm := unsafe { &Realm(function.realm_) }
	realm.function_compilation_activity.compiled++
	realm.function_compilation_activity.constant_slots += u64(executable.constants.len)
	realm.function_compilation_activity.instruction_rows += u64(executable.instructions.len)
	if !function.can_share_function_compilation() || function.source.source_code == none { return }
	key := voidptr(function.data)
	mut entry := FunctionExecutableCacheEntry{
		executable:        executable
		registers_enabled: register_compilation_enabled()
	}
	if primary := realm.function_executable_cache[key] {
		entry = FunctionExecutableCacheEntry{
			...primary
			alternate: &FunctionExecutableCacheEntry{...entry, alternate: primary.alternate}
		}
	}
	realm.function_executable_cache[key] = entry
	realm.function_compilation_activity.entries++
}
