module platform

import os

$if vox_js_heap ? {
	#include <gc/gc.h>
	#include <gc/gc_inline.h>
	#include <gc/gc_mark.h>
}

fn C.GC_get_heap_size() uint
fn C.GC_get_free_bytes() uint
fn C.GC_get_unmapped_bytes() uint
fn C.GC_get_kind_and_size(pointer voidptr, size voidptr) i32
fn C.GC_free(voidptr)
const C.GC_I_PTRFREE i32

fn test_pointer_free_buffers_keep_their_allocation_kind_in_the_collected_heap() {
	$if vox_js_heap ? {
		mut arena := new_arena('collected byte buffers')
		defer { arena.release() }
		assert js_heap_collect_arena(arena)
		for scoped in [false, true] {
			entered := js_heap_enter()
			assert entered != 0
			scope := if scoped { arena.enter() } else { ArenaEntry{} }
			bytes := unsafe { malloc_noscan(4096) }
			text := 'collected UTF-8'.clone()
			pointers := unsafe { malloc(int(sizeof(voidptr))) }
			unsafe {
				assert bytes[4095] == 0
				bytes[4095] = 42
				*(&voidptr(pointers)) = bytes
			}
			if scoped { arena.leave(scope) }
			js_heap_leave(entered)
			js_heap_collect()
			assert js_heap_owns(bytes) && js_heap_owns(text.str) && js_heap_owns(pointers)
			noscan := os.getenv('VOX_JS_HEAP_SCAN_NOSCAN') != '1'
			assert (C.GC_get_kind_and_size(bytes, unsafe { nil }) == C.GC_I_PTRFREE) == noscan
			assert (C.GC_get_kind_and_size(text.str, unsafe { nil }) == C.GC_I_PTRFREE) == noscan
			assert C.GC_get_kind_and_size(pointers, unsafe { nil }) != C.GC_I_PTRFREE
			assert js_heap_arena_owns(arena, bytes) == scoped
			assert js_heap_arena_owns(arena, text.str) == scoped
			assert unsafe { (&u8(*(&voidptr(pointers))))[4095] } == 42
			assert text == 'collected UTF-8'
		}
	}
}

@[noinline]
fn allocate_js_heap_task_buffer(size int) {
	entered := js_heap_enter()
	assert entered != 0
	bytes := unsafe { malloc_noscan(size) }
	unsafe { bytes[0] = 29 }
	js_heap_leave(entered)
}

fn test_collection_growth_tracks_the_live_heap_and_stays_bounded() {
	$if vox_js_heap ? {
		// Explicit thresholds are exercised independently by the stress runs.
		if os.getenv('VOX_JS_HEAP_TASK_BYTES') != '' || os.getenv('VOX_JS_HEAP_ALLOC_BYTES') != ''
			|| os.getenv('VOX_JS_HEAP_STRESS_BYTES') != '' { return }
		mib := 1024 * 1024
		js_heap_collect()
		initial := js_heap_collections()
		assert js_heap_allocated_since_gc() < mib
		allocate_js_heap_task_buffer(16 * mib)
		assert js_heap_collections() > initial
		assert js_heap_allocated_since_gc() < mib

		entered := js_heap_enter()
		kept := unsafe { malloc_noscan(48 * mib) }
		unsafe { kept[16] = 71 }
		js_heap_leave(entered)
		assert js_heap_collect() >= 48 * mib
		large_heap := js_heap_collections()
		for _ in 0 .. 3 { allocate_js_heap_task_buffer(16 * mib) }
		assert js_heap_collections() == large_heap
		assert js_heap_allocated_since_gc() >= 48 * mib
		allocate_js_heap_task_buffer(16 * mib)
		assert js_heap_collections() == large_heap + 1
		assert js_heap_allocated_since_gc() < mib
		assert unsafe { kept[16] } == 71
	}
}

fn test_js_heap_mapped_size_includes_allocated_pages_after_unmapping() {
	$if vox_js_heap ? {
		allocate_js_heap_task_buffer(64 * 1024 * 1024)
		js_heap_collect()
		assert C.GC_get_unmapped_bytes() > 0
		assert js_heap_mapped_bytes() == i64(C.GC_get_heap_size())
		assert js_heap_mapped_bytes() >= js_heap_bytes()
	}
}

fn test_allocation_collection_can_reuse_pages_before_explicit_release() {
	$if vox_js_heap ? {
		if os.getenv('VOX_JS_HEAP_ALLOC_BYTES') != '' || os.getenv('VOX_JS_HEAP_TASK_BYTES') != ''
			|| os.getenv('VOX_JS_HEAP_STRESS_BYTES') != '' || os.getenv('GC_UNMAP_THRESHOLD') != ''
			|| os.getenv('GC_FORCE_UNMAP_ON_GCOLLECT') != '' { return }
		mib := 1024 * 1024
		// Exceed the largest automatic threshold with one allocation. Free it
		// explicitly so the state of its pages cannot depend on stack roots.
		js_heap_collect()
		entered := js_heap_enter()
		assert entered != 0
		block := unsafe { malloc_noscan(136 * mib) }
		assert js_heap_owns(block)
		C.GC_free(block)
		before := js_heap_collections()
		kept := unsafe { malloc_noscan(1) }
		unsafe { kept[0] = 42 }
		assert js_heap_collections() == before + 1
		if os.getenv('VOX_JS_HEAP_RETAIN_ALLOCATION_PAGES') != '0' {
			assert C.GC_get_free_bytes() >= 135 * mib
		} else {
			assert C.GC_get_unmapped_bytes() >= 135 * mib
		}
		js_heap_leave(entered)
		js_heap_collect()
		assert C.GC_get_unmapped_bytes() >= 135 * mib
		assert unsafe { kept[0] } == 42
	}
}

fn test_large_live_heap_task_growth_stays_within_allocation_limit() {
	$if vox_js_heap ? {
		if os.getenv('VOX_JS_HEAP_TASK_BYTES') != '' || os.getenv('VOX_JS_HEAP_ALLOC_BYTES') != ''
			|| os.getenv('VOX_JS_HEAP_STRESS_BYTES') != '' { return }
		mib := 1024 * 1024
		entered := js_heap_enter()
		assert entered != 0
		kept := unsafe { malloc_noscan(136 * mib) }
		unsafe { kept[16] = 93 }
		js_heap_leave(entered)
		assert js_heap_collect() >= 136 * mib
		before := js_heap_collections()
		scaled := os.getenv('VOX_JS_HEAP_SCALE_LARGE_TASKS') != '0'
		tasks := if scaled { 8 } else { 4 }
		for _ in 1 .. tasks { allocate_js_heap_task_buffer(16 * mib) }
		assert js_heap_collections() == before
		allocate_js_heap_task_buffer(16 * mib)
		assert js_heap_collections() == before + 1
		assert js_heap_allocated_since_gc() < mib
		assert unsafe { kept[16] } == 93
	}
}
