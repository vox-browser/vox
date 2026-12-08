// SPDX-License-Identifier: BSD-2-Clause
module libjs

import platform

const native_cache_miss_sample_limit = 16

pub struct NativePendingExecutableDiagnostic {
pub:
	key          string
	filename     string
	name         string
	scope        string
	instructions int
	constants    int
}

pub struct NativeCacheMissDiagnostic {
pub:
	executable     NativePendingExecutableDiagnostic
	invalid_record bool
}

fn native_executable_diagnostic(key string, executable &Executable) NativePendingExecutableDiagnostic {
	return NativePendingExecutableDiagnostic{
		key:          key
		filename:     if code := executable.source_code { code.filename.str() } else { '' }
		name:         executable.name.str()
		scope:        executable.native_cache_scope
		instructions: executable.instructions.len
		constants:    executable.constants.len
	}
}

fn (mut cache NativeCodeCache) record_native_cache_miss(key string, executable &Executable, invalid_record bool) {
	if cache.lookup_misses.len >= native_cache_miss_sample_limit { return }
	for miss in cache.lookup_misses {
		if miss.executable.key == key { return }
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cache.lookup_misses << NativeCacheMissDiagnostic{
		executable: native_executable_diagnostic(key.clone(), executable)
		invalid_record: invalid_record
	}
}

// First distinct misses, retained only by lookup-only VMs with diagnostics on.
pub fn (vm &VM) native_code_cache_miss_diagnostics() []NativeCacheMissDiagnostic {
	tier := vm.native_tier or { return []NativeCacheMissDiagnostic{} }
	cache := tier.persistent or { return []NativeCacheMissDiagnostic{} }
	return cache.lookup_misses.clone()
}

// Read bounded source identities without executing JavaScript, compiling code,
// or serializing the VM/AST/DOM ownership graph.
pub fn (vm &VM) pending_native_code_cache_diagnostics(limit int) []NativePendingExecutableDiagnostic {
	if limit <= 0 { return [] }
	tier := vm.native_tier or { return [] }
	cache := tier.persistent or { return [] }
	mut result := []NativePendingExecutableDiagnostic{}
	for key in cache.pending.keys().sorted() {
		if result.len >= limit { break }
		executable := cache.pending[key] or { continue }
		result << native_executable_diagnostic(key, executable)
	}
	return result
}
