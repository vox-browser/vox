module libjs

import time
import platform

$if test {
	__global regexp_profile_enabled bool
	__global regexp_profile_samples map[string]RegExpProfileSample

	pub struct RegExpProfileSample {
	pub mut:
		pattern string
		flags string
		calls u64
		matches u64
		input_units u64
		engine_ns u64
	}

	// Diagnostic engine-only wall time. This excludes JS result construction,
	// lastIndex conversion and the generic RegExpExec/callback machinery.
	pub fn profile_regexp_patterns_for_testing(enabled bool) []RegExpProfileSample {
		mut result := []RegExpProfileSample{}
		for _, sample in regexp_profile_samples { result << sample }
		regexp_profile_samples = map[string]RegExpProfileSample{}
		regexp_profile_enabled = enabled
		return result
	}

	fn (regex &RegExpObject) profiled_engine_exec(text &PrimitiveString, start uint, mut slots []i32, mut scratch RegexVmScratch) RegexVmResult {
		pattern := regex.pattern.str()
		flags := regex.flags_text.str()
		key := '${flags.len}:${flags}${pattern}'
		started := time.sys_mono_now()
		status := regex.compiled().exec_with_scratch(RegexUtf16Input{units: text.utf16.as_slice()}, start, mut slots, mut scratch)
		elapsed := time.sys_mono_now() - started
		mut sample := regexp_profile_samples[key] or { RegExpProfileSample{pattern: pattern, flags: flags} }
		sample.calls++
		if status == .match { sample.matches++ }
		sample.input_units += u64(text.utf16.len())
		sample.engine_ns += elapsed
		regexp_profile_samples[key] = sample
		return status
	}
}

@[inline]
fn (regex &RegExpObject) execute_engine(mut vm VM, text &PrimitiveString, start uint, mut slots []i32) RegexVmResult {
	// Initializing or growing the reusable vectors must survive temporary
	// scopes entered by the browser or by a caller constructing a match result.
	persistent := platform.enter_persistent_if(platform.transient_arena_entered())
	defer { platform.leave_persistent(persistent) }
	if vm.regexp_match_scratch == unsafe { nil } {
		vm.regexp_match_scratch = RegexVmScratch.new()
	}
	mut scratch := vm.regexp_match_scratch
	$if test {
		if regexp_profile_enabled { return regex.profiled_engine_exec(text, start, mut slots, mut scratch) }
	}
	return regex.compiled().exec_with_scratch(RegexUtf16Input{units: text.utf16.as_slice()}, start, mut slots, mut scratch)
}
