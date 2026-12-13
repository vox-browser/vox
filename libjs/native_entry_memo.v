module libjs

import os
import sync.stdatomic

// Calls between compiled bodies resolve the callee's native entry once per
// tier state instead of on every call. VOX_LIBJS_NATIVE_ENTRY_MEMO=0 keeps
// every call on the tier's entry cache lookup.
const native_entry_memo_enabled = os.getenv('VOX_LIBJS_NATIVE_ENTRY_MEMO') != '0'

__global native_memo_epoch_counter u64

fn next_native_memo_epoch() u64 {
	return stdatomic.add_u64(&native_memo_epoch_counter, 1) + 1
}

// Any change to which entry an executable resolves to must renew the epoch.
@[inline]
fn (mut tier NativeTier) renew_memo_epoch() {
	tier.memo_epoch = next_native_memo_epoch()
}

// Only hits are memoized, and only for executables whose layout the compiler
// vouched for. Profiling counts every entry, and misses keep counting
// interpreted calls for eager compilation, so both stay on the tier's lookup.
@[inline]
fn (tier &NativeTier) memoize_native_entry(executable &Executable, entry NativeEntry, vouched bool) {
	if !native_entry_memo_enabled || !vouched || tier.profiling || voidptr(entry) == unsafe { nil } { return }
	mut owner := unsafe { &Executable(executable) }
	owner.native_entry_memo = voidptr(entry)
	owner.native_entry_epoch = tier.memo_epoch
}

// The memo was recorded for a compiler-vouched layout. Compiler-owned
// executables are immutable while the VM's ownership token is unchanged, so
// the token and the live argument bound are what remains to check.
@[inline]
fn (vm &VM) memo_still_vouched(executable &Executable, arguments u32) bool {
	owner := vm.compiler_validation_owner or { return false }
	return voidptr(executable.compiler_validation.owner) == voidptr(owner)
		&& u64(executable.registers_and_locals_count) + u64(executable.constants.len) + u64(arguments) <= 0xffffffff
}

@[inline]
fn (tier &NativeTier) memoized_native_entry(executable &Executable) voidptr {
	if executable.native_entry_epoch != tier.memo_epoch || !tier.enabled || tier.profiling {
		return unsafe { nil }
	}
	return executable.native_entry_memo
}
