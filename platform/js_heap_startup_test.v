module platform

import os

fn test_initial_task_collection_allows_bounded_startup_growth() {
	$if vox_js_heap ? {
		if os.getenv('VOX_JS_HEAP_TASK_BYTES') != '' || os.getenv('VOX_JS_HEAP_ALLOC_BYTES') != ''
			|| os.getenv('VOX_JS_HEAP_STRESS_BYTES') != '' { return }
		previous := os.getenv('VOX_RETAIN_JS_HEAP_COLD_TASK_THRESHOLD') == '1'
		tasks_before_collection := if previous { 1 } else { 2 }
		assert js_heap_collections() == 0
		for task in 1 .. tasks_before_collection + 1 {
			entered := js_heap_enter()
			assert entered != 0
			bytes := unsafe { malloc_noscan(16 * 1024 * 1024) }
			unsafe { bytes[0] = 29 }
			js_heap_leave(entered)
			assert js_heap_collections() == if task == tasks_before_collection { 1 } else { 0 }
		}
	}
}
