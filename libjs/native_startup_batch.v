module libjs

import os

// Keep the first background compiler job small enough to install useful
// entries promptly. Later jobs use the ordinary bounded queue and include
// bodies prepared without executing author code.
const native_startup_batch_functions = 16
const native_startup_batch_instructions = 1024
const native_cache_prioritize_startup = os.getenv('VOX_LIBJS_NATIVE_CACHE_PRIORITIZE_STARTUP') != '0'
const native_cache_eager_startup_setting = os.getenv('VOX_LIBJS_NATIVE_CACHE_EAGER_STARTUP')
const native_cache_map_quiet_startup = os.getenv('VOX_LIBJS_NATIVE_CACHE_MAP_QUIET_STARTUP') != '0'
const native_cache_quiet_hot_batch = os.getenv('VOX_LIBJS_NATIVE_CACHE_QUIET_HOT_BATCH') == '1'
const native_cache_stream_cold_keys = os.getenv('VOX_LIBJS_NATIVE_CACHE_STREAM_COLD_KEYS') == '1'
const native_cache_startup_work_score = os.getenv('VOX_LIBJS_NATIVE_CACHE_STARTUP_WORK_SCORE') != '0'
const native_cache_startup_measured_work = os.getenv('VOX_LIBJS_NATIVE_CACHE_STARTUP_MEASURED_WORK') != '0'
const native_cache_eager_work_eligibility = os.getenv('VOX_LIBJS_NATIVE_CACHE_EAGER_WORK_ELIGIBILITY') == '1'
const native_cache_resolve_executed_keys_first = os.getenv('VOX_LIBJS_NATIVE_CACHE_RESOLVE_EXECUTED_KEYS_FIRST') == '1'
// Later hot batches may use the same startup window. The cap leaves cold
// bodies for ordinary queue processing even on pages that keep loading code.
const native_eager_startup_batch_limit = if os.getenv('VOX_LIBJS_NATIVE_CACHE_ONE_EAGER_BATCH') == '1' { 1 } else { 3 }
const native_initial_startup_calls = u64(2)
const native_eager_startup_calls = u64(16)
const native_startup_body_weight_limit = u64(native_startup_batch_instructions / native_startup_batch_functions)

struct NativeStartupCandidate {
	key string
	calls u64
	score u64
	executable &Executable
}

// A cold visit already has bytecode for the executed bodies in this queue.
// Drain their key slices before preparing additional uncalled templates.
pub fn (vm &VM) should_defer_native_template_preparation() bool {
	if !native_cache_resolve_executed_keys_first { return false }
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	return cache.cold_executable_cursor < cache.cold_executables.len
}

// Estimate work from call count and bytecode length. Cap the length weight
// at one body's share of the batch because static size overestimates work
// for branches and early returns.
fn native_startup_score(calls u64, length int, use_work_score bool) u64 {
	if !use_work_score || length <= 1 { return calls }
	weight := if u64(length) < native_startup_body_weight_limit { u64(length) } else { native_startup_body_weight_limit }
	maximum := ~u64(0)
	return if calls > maximum / weight { maximum } else { calls * weight }
}

fn (cache &NativeCodeCache) startup_candidates(tier &NativeTier, deferred bool, minimum_calls u64) []NativeStartupCandidate {
	mut candidates := []NativeStartupCandidate{}
	for slot in tier.entry_cache {
		// Counts cover the current direct-mapped slot residency. A collision
		// can lose observations, but cannot assign them to another body.
		if slot.interpreted_calls < minimum_calls
			&& (!native_cache_eager_work_eligibility || minimum_calls != native_eager_startup_calls
			|| !slot.has_eager_startup_work()) { continue }
		key := cache.keys[voidptr(slot.executable)] or { continue }
		if deferred != (key == '') { continue }
		executable := if deferred { slot.executable } else { cache.pending[key] or { continue } }
		if executable.instructions.len <= native_startup_batch_instructions {
			score := native_startup_candidate_score(slot, executable.instructions.len)
			candidates << NativeStartupCandidate{key, slot.interpreted_calls, score, executable}
		}
	}
	return candidates
}

fn compare_native_startup_candidates(a &NativeStartupCandidate, b &NativeStartupCandidate) int {
	if a.score != b.score { return if a.score > b.score { -1 } else { 1 } }
	if a.calls != b.calls { return if a.calls > b.calls { -1 } else { 1 } }
	if a.key == '' && b.key == '' {
		return compare_strings(&a.executable.native_cache_scope, &b.executable.native_cache_scope)
	}
	return compare_strings(&a.key, &b.key)
}

// Move the first batch's hot executables to the front of the unresolved queue.
// The ordinary resolver still checks the disk for entries published by siblings.
fn (mut cache NativeCodeCache) prioritize_cold_native_cache_keys(tier &NativeTier, minimum_calls u64) int {
	mut candidates := cache.startup_candidates(tier, true, minimum_calls)
	if candidates.len == 0 { return 0 }
	candidates.sort_with_compare(compare_native_startup_candidates)
	mut priority := map[voidptr]bool{}
	mut instructions := 0
	for candidate in candidates {
		if priority.len == native_startup_batch_functions { break }
		length := candidate.executable.instructions.len
		if instructions + length > native_startup_batch_instructions { continue }
		priority[voidptr(candidate.executable)] = true
		instructions += length
	}
	start := cache.cold_executable_cursor
	mut front := start
	for index in start .. cache.cold_executables.len {
		executable := cache.cold_executables[index]
		if voidptr(executable) !in priority { continue }
		cache.cold_executables[index] = cache.cold_executables[front]
		cache.cold_executables[front] = executable
		front++
		if front - start == priority.len { break }
	}
	return front - start
}

fn (mut tier NativeTier) note_eager_startup_candidate(executable &Executable) {
	mut cache := tier.persistent or { return }
	if !cache.collect_cold_executables || executable.instructions.len > native_startup_batch_instructions { return }
	key := cache.keys[voidptr(executable)] or { return }
	if key == '' || (native_cache_eager_work_eligibility && key in cache.pending) {
		cache.eager_startup_candidate = true
	}
}

// On a large cold queue, enough interpreted calls justify arming a short
// timer while fetches are still active. Recheck the live slots when it fires.
pub fn (vm &VM) has_eager_native_startup_work() bool {
	if !native_cache_prioritize_startup || native_cache_eager_startup_setting == '0' { return false }
	tier := vm.native_tier or { return false }
	cache := tier.persistent or { return false }
	return cache.collect_cold_executables && cache.eager_startup_candidate
		&& cache.eager_startup_batches < native_eager_startup_batch_limit
		&& cache.cold_executables.len >= cold_native_cache_key_batch_size
		&& eager_native_startup_enabled(native_cache_eager_startup_setting, cache.arm64_runner, cache.compiler)
}

fn eager_native_startup_enabled(setting string, arm64_runner string, compiler string) bool {
	if setting == '1' { return true }
	// Use the early window by default when a packaged runner can install a
	// small batch in-process. Other compilers retain the quiet checkpoint.
	return setting != '0' && native_packaged_arm64_batches_enabled(arm64_runner, compiler)
}

fn native_packaged_arm64_batches_enabled(arm64_runner string, compiler string) bool {
	$if macos && arm64 {
		return arm64_runner != '' && native_arm64_jit_enabled && native_compiler_arm64_object
			&& use_native_arm64_batch_tables()
			&& (os.find_abs_path_of_executable(compiler) or { '' }) == '/usr/bin/clang'
	} $else {
		return false
	}
}

fn (cache &NativeCodeCache) can_map_packaged_batches() bool {
	return !native_regenerate_packaged_preamble
		&& native_packaged_arm64_batches_enabled(cache.arm64_runner, cache.compiler)
		&& os.is_file(cache.packaged_compiler.object)
}

fn (mut tier NativeTier) resolve_startup_native_cache_keys() bool {
	cache := tier.persistent or { return false }
	if !native_cache_prioritize_startup || !cache.collect_cold_executables
		|| cache.stats.compiled_executables != 0 { return false }
	return tier.resolve_hot_native_cache_keys(native_initial_startup_calls)
}

// The eager window may have compiled code before the most active callbacks
// run. Give the quiet checkpoint one bounded batch of the newly hot bodies
// before the ordinary resolver stops collecting startup work.
fn (mut tier NativeTier) resolve_quiet_hot_native_batch() bool {
	mut cache := tier.persistent or { return false }
	if !native_cache_quiet_hot_batch || !native_cache_map_quiet_startup || !native_cache_prioritize_startup
		|| !cache.collect_cold_executables
		|| cache.quiet_hot_batch_attempted || cache.eager_startup_batches == 0
		|| cache.stats.compiled_executables == 0 || !cache.can_map_packaged_batches() {
		return false
	}
	cache.quiet_hot_batch_attempted = true
	ready := tier.resolve_hot_native_cache_keys(native_eager_startup_calls)
		|| cache.startup_candidates(tier, false, native_eager_startup_calls).len != 0
	cache.stop_startup_meter_if_unused()
	return ready
}

fn (mut tier NativeTier) resolve_hot_native_cache_keys(minimum_calls u64) bool {
	mut cache := tier.persistent or { return false }
	cache.eager_startup_candidate = false
	priority := cache.prioritize_cold_native_cache_keys(tier, minimum_calls)
	if priority > 0 {
		// The startup worker can overlap author execution. Newly discovered bodies
		// still defer their keys until the usual bulk preparation begins.
		tier.resolve_native_cache_key_queue(priority, true)
	} else if !native_cache_eager_work_eligibility || minimum_calls != native_eager_startup_calls {
		return false
	}
	return cache.startup_candidates(tier, false, minimum_calls).len != 0
}

fn (mut tier NativeTier) resolve_background_native_cache_keys() bool {
	if tier.resolve_startup_native_cache_keys() { return true }
	if tier.resolve_cold_native_cache_keys(cold_native_cache_key_batch_size) { return true }
	// Once a full batch is ready, the packaged mapper can publish it while
	// the VM yields before resolving the next slice of the cold queue.
	cache := tier.persistent or { return false }
	return native_cache_stream_cold_keys && cache.pending.len >= native_batch_receipt_limit
		&& (cache.stats.compiled_executables > 0 || native_cache_map_quiet_startup)
		&& cache.can_map_packaged_batches()
}

fn (mut cache NativeCodeCache) select_background_batch(vm &VM, tier &NativeTier) !([]string, []&Executable) {
	if cache.stats.compiled_executables != 0 { return cache.select_batch(vm) }
	keys, selected, _ := cache.select_hot_native_cache_batch(vm, tier, native_initial_startup_calls)!
	if keys.len == 0 { return cache.select_batch(vm) }
	return keys, selected
}

fn (cache &NativeCodeCache) select_hot_native_cache_batch(vm &VM, tier &NativeTier, minimum_calls u64) !([]string, []&Executable, u64) {
	mut candidates := cache.startup_candidates(tier, false, minimum_calls)
	candidates.sort_with_compare(compare_native_startup_candidates)
	mut keys := []string{cap: native_startup_batch_functions}
	mut selected := []&Executable{cap: native_startup_batch_functions}
	mut instructions := 0
	mut work_selected := u64(0)
	for candidate in candidates {
		if keys.len == native_startup_batch_functions { break }
		length := candidate.executable.instructions.len
		if instructions + length > native_startup_batch_instructions || candidate.key in keys { continue }
		vm.validate_native_candidate(candidate.executable)!
		keys << candidate.key
		selected << candidate.executable
		instructions += length
		if candidate.calls < minimum_calls { work_selected++ }
	}
	return keys, selected, work_selected
}
