module libjs

import platform

@[heap]
struct FunctionRegisterNameIndex {
	count int
	data  voidptr
mut:
	positions map[u64]int
}

$if test {
	__global register_call_metadata_disabled bool
	__global register_call_metadata_diagnostics bool
	__global register_call_metadata_reads u64
	pub fn set_register_call_metadata_for_testing(enabled bool) {
		register_call_metadata_disabled = !enabled
	}
	pub fn diagnose_register_call_metadata_for_testing(enabled bool) u64 {
		previous := register_call_metadata_reads
		register_call_metadata_reads = 0
		register_call_metadata_diagnostics = enabled
		return previous
	}
}

fn use_register_call_metadata() bool {
	$if test {
		if register_call_metadata_disabled { return false }
	}
	return true
}

// The compiled body's bounded name index can rule out absent bindings.
// Hash collisions still use the original exact comparison.
fn (executable &Executable) indexed_register_name(name Utf16String) ?bool {
	bindings := executable.function_register_bindings
	count := bindings.len
	if count < 8 || count > 256 { return none }
	// Closure instances share this realm-local compiled body and its immutable
	// register metadata. Build one name index for that body, not per closure.
	mut owner := unsafe { &Executable(executable) }
	mut index := owner.register_name_index or { &FunctionRegisterNameIndex{} }
	if index.count != count || index.data != bindings.data {
		persistent := platform.enter_persistent()
		index = &FunctionRegisterNameIndex{ count: count, data: bindings.data }
		for position, binding in bindings {
			index.positions[binding_lookup_hash(binding.name)] = position
		}
		owner.register_name_index = index
		platform.leave_persistent(persistent)
	}
	$if test {
		if register_call_metadata_diagnostics { register_call_metadata_reads++ }
	}
	position := index.positions[binding_lookup_hash(name)] or { return false }
	if bindings[position].name == name { return true }
	return none
}
