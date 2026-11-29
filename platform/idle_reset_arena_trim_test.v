module platform

#include "@DIR/arena_page_retirement_test.h"

fn C.vox_arena_test_unused_resident_bytes(start voidptr, bytes uint) uint

// A reset that keeps warm pages lists the arena; the idle cleanup discards
// those pages and keeps the arena usable.
fn test_idle_cleanup_trims_pages_that_reset_arenas_kept_warm() {
	$if !prealloc {
		return
	}
	if arenas_poisoned() { return }
	mut arena := new_arena('warm reset scratch')
	entry := arena.enter()
	warm := []u8{len: 120 * 1024, init: 5}
	assert warm[warm.len - 1] == 5
	arena.leave(entry)
	arena.reset()
	assert arena.idle_trim_listed
	first := arena.scope.first
	assert C.vox_arena_test_unused_resident_bytes(first.current, uint(first.stop) - uint(first.current)) > 0
	release_unused_browser_memory()
	assert !arena.idle_trim_listed && idle_trim_arenas.len == 0
	assert C.vox_arena_test_unused_resident_bytes(first.current, uint(first.stop) - uint(first.current)) == 0
	// The collected heap's root scan stops at each block's cursor: scanning
	// the empty block would fault the discarded pages back in.
	if js_heap_enabled() {
		js_heap_collect()
		assert C.vox_arena_test_unused_resident_bytes(first.current, uint(first.stop) - uint(first.current)) == 0
	}
	again := arena.enter()
	refill := []u8{len: 120 * 1024, init: 9}
	assert refill.all(it == 9)
	arena.leave(again)
	// Releasing a listed arena removes it from the list.
	arena.reset()
	assert idle_trim_arenas.len == 1
	arena.release()
	assert idle_trim_arenas.len == 0
}
