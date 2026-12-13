// SPDX-License-Identifier: BSD-2-Clause
@[has_globals]
module libjs

import os
import platform
import processmetrics

// VOX_LIBJS_FUNCTION_PROFILE=1: count entries of every ECMAScript function body
// and sample the calling thread's retired instructions around every 16th entry
// of each, as VOX_LIBJS_NATIVE_FUNCTION_PROFILE does for native functions.
// Nested calls overlap, so the inclusive figures are leads for attribution,
// not an additive breakdown. Bodies entered through other paths, such as
// resumed async and generator frames, are not counted.
const function_body_profile_enabled = os.getenv('VOX_LIBJS_FUNCTION_PROFILE') != ''
const function_body_profile_stride = u64(16)
// VOX_LIBJS_FUNCTION_PROFILE=self measures every entry and also attributes
// each body's exclusive instructions: its own minus those of profiled bodies
// it entered. Recursive bodies are then not counted once per level.
const function_body_profile_exclusive = os.getenv('VOX_LIBJS_FUNCTION_PROFILE') == 'self'

struct FunctionBodyProfile {
mut:
	name                   string
	calls                  u64
	samples                u64
	inclusive_instructions u64
	exclusive_instructions u64
}

__global function_body_profiles map[voidptr]&FunctionBodyProfile
// Instructions of profiled bodies entered from each open profiled body.
__global function_body_profile_children []u64

struct FunctionBodyProfileSample {
	profile &FunctionBodyProfile = unsafe { nil }
	start   processmetrics.InstructionSnapshot
}

fn function_body_profile_name(executable &Executable) string {
	mut name := executable.name.str()
	if name == '' { name = '<anonymous>' }
	mut location := ''
	if source := executable.source_code {
		location = source.filename.str()
		if slash := location.last_index('/') { location = location[slash + 1..] }
	}
	if executable.bytecode_source_positions.len > 0 {
		start := executable.bytecode_source_positions[0].start
		location += ':${start.line}:${start.column}'
	}
	return '${name}@${location}'
}

// VOX_LIBJS_FUNCTION_PROFILE_SOURCE=TEXT: with the function profile, print
// the start of the source of each profiled body whose name contains TEXT, and
// of the script that holds it, when the body is first entered.
const function_body_profile_source_match = os.getenv('VOX_LIBJS_FUNCTION_PROFILE_SOURCE')

fn report_function_body_profile_source(executable &Executable, name string) {
	source := executable.source_code or {
		eprintln('VOX_LIBJS_FUNCTION_PROFILE_SOURCE ${name} no-source')
		return
	}
	count := source.unit_count()
	start := if executable.bytecode_source_positions.len > 0 {
		int(executable.bytecode_source_positions[0].start.offset)
	} else {
		0
	}
	body_start := if start < count { start } else { 0 }
	body := source.units_between(body_start, if body_start + 2000 < count { body_start + 2000 } else { count }).str()
	head := source.units_between(0, if count < 600 { count } else { 600 }).str()
	eprintln('VOX_LIBJS_FUNCTION_PROFILE_SOURCE ${name} units=${count} offset=${start} body=${body.replace('\n', ' ')}')
	eprintln('VOX_LIBJS_FUNCTION_PROFILE_SOURCE ${name} script-head=${head.replace('\n', ' ')}')
}

@[noinline]
fn begin_function_body_profile(executable &Executable) FunctionBodyProfileSample {
	key := voidptr(executable)
	mut profile := function_body_profiles[key] or {
		persistent := platform.enter_persistent()
		created := &FunctionBodyProfile{ name: function_body_profile_name(executable).clone() }
		function_body_profiles[key] = created
		if function_body_profile_source_match != '' && created.name.contains(function_body_profile_source_match) {
			report_function_body_profile_source(executable, created.name)
		}
		platform.leave_persistent(persistent)
		created
	}
	profile.calls++
	if !function_body_profile_exclusive && (profile.calls - 1) % function_body_profile_stride != 0 {
		return FunctionBodyProfileSample{}
	}
	if function_body_profile_exclusive {
		persistent := platform.enter_persistent()
		function_body_profile_children << u64(0)
		platform.leave_persistent(persistent)
	}
	return FunctionBodyProfileSample{ profile: profile, start: processmetrics.thread_instruction_snapshot() }
}

@[noinline]
fn finish_function_body_profile(sample FunctionBodyProfileSample) {
	if sample.profile == unsafe { nil } { return }
	children := if function_body_profile_exclusive && function_body_profile_children.len > 0 {
		function_body_profile_children.pop()
	} else {
		u64(0)
	}
	if !sample.start.available { return }
	end := processmetrics.thread_instruction_snapshot()
	if end.available && end.instructions >= sample.start.instructions {
		elapsed := end.instructions - sample.start.instructions
		mut profile := unsafe { sample.profile }
		profile.samples++
		profile.inclusive_instructions += elapsed
		if function_body_profile_exclusive {
			profile.exclusive_instructions += if elapsed > children { elapsed - children } else { 0 }
			if function_body_profile_children.len > 0 {
				function_body_profile_children[function_body_profile_children.len - 1] += elapsed
			}
		}
	}
}

// One line per function body, ordered by entries times the mean sampled
// inclusive instructions. Prints nothing unless the profile is enabled.
pub fn report_function_body_profile(label string) {
	if !function_body_profile_enabled || function_body_profiles.len == 0 { return }
	mut rows := []&FunctionBodyProfile{}
	for _, profile in function_body_profiles { rows << profile }
	rows.sort_with_compare(fn (a &&FunctionBodyProfile, b &&FunctionBodyProfile) int {
		ea := function_body_profile_estimate(*a)
		eb := function_body_profile_estimate(*b)
		return if ea > eb { -1 } else if ea < eb { 1 } else { 0 }
	})
	for index, row in rows {
		if index >= 400 { break }
		mean := if row.samples == 0 { u64(0) } else { row.inclusive_instructions / row.samples }
		eprintln('VOX_LIBJS_FUNCTION_PROFILE ${label} calls=${row.calls} samples=${row.samples} mean=${mean} estimate=${function_body_profile_estimate(row)} exclusive=${row.exclusive_instructions} name=${row.name}')
	}
}

fn function_body_profile_estimate(row &FunctionBodyProfile) u64 {
	if function_body_profile_exclusive { return row.exclusive_instructions }
	if row.samples == 0 { return 0 }
	return row.inclusive_instructions / row.samples * row.calls
}
