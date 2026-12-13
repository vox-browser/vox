// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjs

import os
import platform
import processmetrics

// VOX_LIBJS_NATIVE_FUNCTION_PROFILE=1: count calls of every native function
// (builtins and host/DOM bindings) and sample the calling thread's retired
// instructions around every 16th call of each. Nested calls overlap, so the
// inclusive figures are leads for attribution, not an additive breakdown.
// report_native_function_profile() prints the largest estimated totals.
const native_function_profile_enabled = os.getenv('VOX_LIBJS_NATIVE_FUNCTION_PROFILE') != ''
const native_function_profile_stride = u64(16)

struct NativeFunctionProfile {
mut:
	name                   string
	calls                  u64
	samples                u64
	inclusive_instructions u64
}

__global native_function_profiles map[voidptr]&NativeFunctionProfile

@[noinline]
fn invoke_profiled_native_function(function &NativeFunction, mut vm VM, behaviour NativeFunctionPointer) !Value {
	key := voidptr(function)
	mut profile := native_function_profiles[key] or {
		persistent := platform.enter_persistent()
		created := &NativeFunctionProfile{ name: function.name.str().clone() }
		native_function_profiles[key] = created
		platform.leave_persistent(persistent)
		created
	}
	profile.calls++
	if (profile.calls - 1) % native_function_profile_stride != 0 { return behaviour(mut vm) }
	start := processmetrics.thread_instruction_snapshot()
	defer {
		if start.available {
			end := processmetrics.thread_instruction_snapshot()
			if end.available && end.instructions >= start.instructions {
				profile.samples++
				profile.inclusive_instructions += end.instructions - start.instructions
			}
		}
	}
	return behaviour(mut vm)
}

// One line per native function, ordered by calls times the mean sampled
// inclusive instructions. Prints nothing unless the profile is enabled.
pub fn report_native_function_profile(label string) {
	if !native_function_profile_enabled || native_function_profiles.len == 0 { return }
	mut rows := []&NativeFunctionProfile{}
	for _, profile in native_function_profiles { rows << profile }
	rows.sort_with_compare(fn (a &&NativeFunctionProfile, b &&NativeFunctionProfile) int {
		ea := native_function_profile_estimate(*a)
		eb := native_function_profile_estimate(*b)
		return if ea > eb { -1 } else if ea < eb { 1 } else { 0 }
	})
	for index, row in rows {
		if index >= 200 { break }
		mean := if row.samples == 0 { u64(0) } else { row.inclusive_instructions / row.samples }
		eprintln('VOX_LIBJS_NATIVE_FUNCTION_PROFILE ${label} name=${row.name} calls=${row.calls} samples=${row.samples} mean=${mean} estimate=${native_function_profile_estimate(row)}')
	}
}

fn native_function_profile_estimate(row &NativeFunctionProfile) u64 {
	if row.samples == 0 { return 0 }
	return row.inclusive_instructions / row.samples * row.calls
}
