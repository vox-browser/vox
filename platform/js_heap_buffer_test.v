module platform

$if vox_js_heap ? {
	#include <gc/gc_mark.h>
	fn C.GC_get_kind_and_size(voidptr, voidptr) i32
	fn C.GC_malloc_atomic(uint) voidptr
}

fn test_collected_buffers_keep_noscan_and_scope_ownership() {
	$if vox_js_heap ? {
		persistent := enter_persistent()
		defer { leave_persistent(persistent) }
		entered := js_heap_enter()
		assert entered != 0
		atomic_kind := C.GC_get_kind_and_size(C.GC_malloc_atomic(64), unsafe { nil })
		bytes := unsafe { malloc_noscan(64) }
		zeroed := vcalloc_noscan(64)
		text := 'collected string'.clone()
		ordinary := vcalloc(64)
		js_heap_leave(entered)
		js_heap_collect()
		assert js_heap_keeps(bytes) && js_heap_keeps(zeroed) && js_heap_keeps(text.str)
		assert C.GC_get_kind_and_size(bytes, unsafe { nil }) == atomic_kind
		assert C.GC_get_kind_and_size(zeroed, unsafe { nil }) == atomic_kind
		assert C.GC_get_kind_and_size(text.str, unsafe { nil }) == atomic_kind
		assert C.GC_get_kind_and_size(ordinary, unsafe { nil }) != atomic_kind
		assert text == 'collected string'
		for index in 0 .. 64 { assert unsafe { zeroed[index] } == 0 }

		mut owner := new_retained_arena('pointer-free buffer test')
		defer { owner.release() }
		assert js_heap_collect_arena(owner.arena)
		mut scope := owner.enter_nested()
		scoped := unsafe { malloc_noscan(64) }
		unsafe { scoped[17] = 253 }
		scope.finish()
		js_heap_collect()
		assert owner.arena.contains(scoped) && !js_heap_keeps(scoped)
		assert C.GC_get_kind_and_size(scoped, unsafe { nil }) == atomic_kind
		assert unsafe { scoped[17] } == 253
	}
}
