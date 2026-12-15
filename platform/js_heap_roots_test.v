module platform

import os

$if vox_js_heap ? {
	#include <gc/gc.h>
	#include <unistd.h>

	fn C.GC_get_parallel() int
	fn C.sysconf(int) i64
	#include "@VMODROOT/platform/js_heap_roots_test.h"

	fn C.vox_js_heap_root_ranges() i64
	fn C.vox_js_heap_roots_test_load() int
	fn C.vox_js_heap_roots_test_keep(value voidptr)
	fn C.vox_js_heap_roots_test_kept() voidptr
	fn C.vox_js_heap_roots_test_classifies_images() int
}

// libgc aborts at 2048 ranges of static data. A browser process has about a
// thousand from system libraries alone, and AppKit loads more on demand:
// focusing a text field added enough to end the process.
fn test_system_libraries_do_not_fill_the_root_table() {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		if !js_heap_enabled() { return }
		before := C.vox_js_heap_root_ranges()
		assert before > 0 && before < 400
		$if macos {
			assert C.vox_js_heap_roots_test_load() > 100
			assert C.vox_js_heap_root_ranges() - before < 40
		}
		assert js_heap_collect() >= 0
	}
}

// Shared-cache images are declined from their header without a name lookup;
// this program's own image still registers its static data.
fn test_image_roots_come_from_images_outside_the_shared_cache() {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		if !js_heap_enabled() { return }
		assert C.vox_js_heap_roots_test_classifies_images() == 1
		assert C.vox_js_heap_root_ranges() > 0
	}
}

@[noinline]
fn js_heap_roots_test_allocate() voidptr {
	entered := js_heap_enter()
	mut values := []u64{len: 4096}
	js_heap_leave(entered)
	values[0] = 0x1234567890abcdef
	C.vox_js_heap_roots_test_keep(values.data)
	return js_heap_weak_cell_new(values.data)
}

@[noinline]
fn js_heap_roots_test_clear_stack(depth int) u64 {
	mut words := [512]u64{}
	words[depth % 512] = u64(depth)
	return if depth == 0 { words[0] } else { words[depth % 512] + js_heap_roots_test_clear_stack(depth - 1) }
}

fn test_this_programs_static_data_is_still_scanned() {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		if !js_heap_enabled() { return }
		cell := js_heap_roots_test_allocate()
		assert js_heap_roots_test_clear_stack(40) > 0
		js_heap_collect()
		kept := C.vox_js_heap_roots_test_kept()
		assert kept != unsafe { nil } && js_heap_weak_cell_read(cell) == kept
		assert unsafe { *(&u64(kept)) } == 0x1234567890abcdef
	}
}

@[noinline]
fn js_heap_roots_test_store_arena_candidates(mut arena Arena) []voidptr {
	word_count := 4151
	entry := arena.enter()
	roots := unsafe { &voidptr(malloc(word_count * int(sizeof(voidptr)))) }
	unsafe { vmemset(roots, 0, word_count * int(sizeof(voidptr))) }
	arena.leave(entry)

	// After the leading empty group, exercise both halves of a pair on their
	// own and together, the scan chunk boundaries, a wholly empty intervening
	// chunk, and an interior pointer in the partial final group.
	// Fill all lanes of a pair between sparse groups, so a misplaced
	// section flag cannot drop a root at either end of a vector.
	mut offsets := [8, 9, 11, 12, 14, 15, 32, 33, 34, 35, 36, 37, 38, 39,
		40, 41, 42, 43, 44, 45, 46, 47, 63, 64, 65, 68, 71, 72, 129, 138, 147, 156,
		165, 174, 255, 263, 264, 271, 511, 512, 519, 520, 959, 1015, 1023, 1024, 1025,
		1032, 1035, 2047, 2048, 2065, 2084, 4138, 4150]
	// A single interior pointer in each successive pair, shifting by one
	// lane each time. A live neighbour cannot mask a missed half or lane.
	for lane in 0 .. 16 { offsets << 1280 + 17 * lane }
	mut weak := []voidptr{cap: offsets.len}
	for index in 0 .. offsets.len {
		// Interleave allocations across the two halves of the scan. The
		// marker sees roots in address order, separate from allocation order.
		position := if index % 2 == 0 { index / 2 } else { (offsets.len + 1) / 2 + index / 2 }
		offset := offsets[position]
		entered := js_heap_enter()
		// The last payload block must be in a different 16 MiB subdivision
		// from its allocation start, regardless of alignment.
		bytes := if index == 0 { 17 * 1024 * 1024 } else { 128 * 1024 }
		object := unsafe { &u64(malloc_noscan(bytes)) }
		// Keep the object alive through an interior address in a later heap block.
		// The first reference also crosses a heap-section filter bucket.
		interior := unsafe { object + bytes / int(sizeof(u64)) - 7 }
		unsafe { *interior = 392 + u64(index) }
		js_heap_leave(entered)
		candidate := unsafe { voidptr(&u8(interior) + (index % 2) * 3) }
		// Repeating an interior pointer across lanes and scan groups must
		// retain it. Distinct following pointers must still be marked.
		unsafe {
			if offset > offsets[0] && (offset < 1280 || offset >= 1552) && offset - 1 !in offsets {
				roots[offset - 1] = candidate
			}
			roots[offset] = candidate
		}
		weak << js_heap_weak_cell_new(candidate)
	}
	return weak
}

fn test_interior_heap_pointers_survive_across_arena_root_scan_boundaries() {
	$if vox_js_heap ? {
		entered := js_heap_enter()
		js_heap_leave(entered)
		if !js_heap_enabled() { return }
		mut arena := new_arena('arena root scan boundaries')
		defer { arena.release() }
		weak := js_heap_roots_test_store_arena_candidates(mut arena)
		assert js_heap_roots_test_clear_stack(40) > 0
		js_heap_collect()
		for index, cell in weak {
			object := js_heap_weak_cell_read(cell)
			assert object != unsafe { nil }
			assert unsafe { *(&u64(&u8(object) - (index % 2) * 3)) } == 392 + u64(index)
		}
	}
}

// Force growth after the first scan. Both the original roots and the
// first and last payload bytes of a new large object must remain visible.
@[noinline]
fn js_heap_add_boundary_roots(mut arena Arena) []voidptr {
	entry := arena.enter()
	roots := unsafe { &voidptr(malloc(2048 * int(sizeof(voidptr)))) }
	unsafe { vmemset(roots, 0, 2048 * int(sizeof(voidptr))) }
	arena.leave(entry)
	mut weak := []voidptr{cap: 2}
	for index in 0 .. 2 {
		entered := js_heap_enter()
		size := 8 * 1024 * 1024
		base := unsafe { &u8(malloc_noscan(size)) }
		assert js_heap_owns(base)
		target := unsafe { base + index * (size - 1) }
		unsafe { *target = u8(81 + index) }
		js_heap_leave(entered)
		unsafe { roots[index * 2047] = target }
		weak << js_heap_weak_cell_new(target)
	}
	return weak
}

fn test_arena_roots_cover_new_heap_sections_after_growth() {
	$if vox_js_heap ? {
		entered := js_heap_enter()
		js_heap_leave(entered)
		if !js_heap_enabled() { return }
		mut arena := new_arena('arena root growth')
		defer { arena.release() }
		old := js_heap_roots_test_store_arena_candidates(mut arena)
		js_heap_collect()
		fresh := js_heap_add_boundary_roots(mut arena)
		assert js_heap_roots_test_clear_stack(40) > 0
		js_heap_collect()
		for cell in old {
			assert js_heap_weak_cell_read(cell) != unsafe { nil }
		}
		for index, cell in fresh {
			target := js_heap_weak_cell_read(cell)
			assert target != unsafe { nil }
			assert unsafe { *(&u8(target)) } == u8(81 + index)
		}
	}
}

// The heap marks with helper threads: libgc configured a single marker unless
// GC_MARKERS was set, so every collection marked on the main thread alone.
fn test_collections_mark_with_helper_threads() {
	$if vox_js_heap ? {
		if js_heap_enter() != 0 { js_heap_leave(1) }
		// A caller's own GC_MARKERS (or the control setting) chooses the markers.
		if !js_heap_enabled() || os.getenv('GC_MARKERS') != '' { return }
		$if macos || linux {
			if os.getenv('VOX_JS_HEAP_PARALLEL_MARK') != '0' && C.sysconf(C._SC_NPROCESSORS_ONLN) > 1 {
				assert C.GC_get_parallel() != 0
			}
		}
		assert js_heap_collect() >= 0
	}
}
