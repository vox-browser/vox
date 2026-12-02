module platform

import os

$if vox_js_heap ? {
	#include <gc/gc.h>
}

fn C.GC_get_heap_size() uint
fn C.GC_get_unmapped_bytes() uint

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
		allocate_js_heap_task_buffer(16 * mib)
		assert js_heap_collections() > initial

		entered := js_heap_enter()
		kept := unsafe { malloc_noscan(48 * mib) }
		unsafe { kept[16] = 71 }
		js_heap_leave(entered)
		assert js_heap_collect() >= 48 * mib
		large_heap := js_heap_collections()
		for _ in 0 .. 3 { allocate_js_heap_task_buffer(16 * mib) }
		assert js_heap_collections() == large_heap
		allocate_js_heap_task_buffer(16 * mib)
		assert js_heap_collections() == large_heap + 1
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
