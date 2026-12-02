module libjs

// Keep the first background compiler job small enough to install useful
// entries promptly. Later jobs use the ordinary bounded queue and include
// bodies prepared without executing author code.
const native_startup_batch_functions = 16
const native_startup_batch_instructions = 1024

struct NativeStartupCandidate {
	key string
	calls u64
	executable &Executable
}

fn (cache &NativeCodeCache) select_background_batch(tier &NativeTier) !([]string, []&Executable) {
	if cache.stats.compiled_executables != 0 { return cache.select_batch() }
	mut candidates := []NativeStartupCandidate{}
	for slot in tier.entry_cache {
		// Counts cover the current direct-mapped slot residency. A collision
		// can lose observations, but cannot assign them to another body.
		if slot.interpreted_calls < 2 { continue }
		key := cache.keys[voidptr(slot.executable)] or { continue }
		executable := cache.pending[key] or { continue }
		if executable.instructions.len <= native_startup_batch_instructions {
			candidates << NativeStartupCandidate{key, slot.interpreted_calls, executable}
		}
	}
	if candidates.len == 0 { return cache.select_batch() }
	candidates.sort_with_compare(fn (a &NativeStartupCandidate, b &NativeStartupCandidate) int {
		if a.calls == b.calls { return compare_strings(&a.key, &b.key) }
		return if a.calls > b.calls { -1 } else { 1 }
	})
	mut keys := []string{cap: native_startup_batch_functions}
	mut selected := []&Executable{cap: native_startup_batch_functions}
	mut instructions := 0
	for candidate in candidates {
		if keys.len == native_startup_batch_functions { break }
		length := candidate.executable.instructions.len
		if instructions + length > native_startup_batch_instructions || candidate.key in keys { continue }
		candidate.executable.validate(0)!
		keys << candidate.key
		selected << candidate.executable
		instructions += length
	}
	return keys, selected
}
