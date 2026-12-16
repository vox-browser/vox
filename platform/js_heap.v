module platform

// Collected heap for JavaScript-time allocations (`-d vox_js_heap`, -prealloc
// only; see js_heap.h). Without the define every function is inert.
$if vox_js_heap ? {
	#flag -I @VEXEROOT/thirdparty/libgc/include
	#flag -I @VEXEROOT/thirdparty/libgc
	#flag @VMODROOT/platform/js_heap_gc.o
	#flag @VMODROOT/platform/js_heap.o
	#include "@VMODROOT/platform/js_heap.h"
}

fn C.vox_js_heap_enter() int
fn C.vox_js_heap_set_collection_trace(fn () u64, fn (u64))
fn C.vox_js_heap_leave(entered int)
fn C.vox_js_heap_collect() i64
fn C.vox_js_heap_enabled() int
fn C.vox_js_heap_bytes() i64
fn C.vox_js_heap_mapped_bytes() i64
fn C.vox_js_heap_collections() i64
fn C.vox_js_heap_allocated_total() i64
fn C.vox_js_heap_allocated_since_gc() i64
fn C.vox_js_heap_owns(pointer voidptr) int
fn C.vox_js_heap_collect_scope(scope voidptr, reserve i64) int
fn C.vox_js_heap_routes_scope(scope voidptr) int
fn C.vox_js_heap_scope_owns(scope voidptr, pointer voidptr) int
fn C.vox_js_heap_has_retired() int
fn C.vox_js_heap_keeps(pointer voidptr) int
fn C.vox_js_heap_weak_cell_new(target voidptr) voidptr
fn C.vox_js_heap_weak_cell_read(slot voidptr) voidptr
fn C.vox_js_heap_weak_cell_epoch() u64

// Starts routing this thread's persistent allocations to the collected heap
// (main thread only); pass the result to js_heap_leave().
@[inline]
pub fn js_heap_enter() int {
	$if vox_js_heap ? {
		return C.vox_js_heap_enter()
	}
	return 0
}

@[inline]
pub fn js_heap_leave(entered int) {
	$if vox_js_heap ? {
		C.vox_js_heap_leave(entered)
	}
}

pub fn js_heap_enabled() bool {
	$if vox_js_heap ? {
		return C.vox_js_heap_enabled() != 0
	}
	return false
}

// The callbacks run on the collecting thread and must not allocate through V.
pub fn set_js_heap_collection_trace(begin fn () u64, finish fn (u64)) {
	$if vox_js_heap ? {
		C.vox_js_heap_set_collection_trace(begin, finish)
	}
}

// Frees unreachable collected objects. Call only when no JavaScript runs and
// no worker holds the only reference to a main-thread object.
pub fn js_heap_collect() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_collect()
	}
	return 0
}

// Bytes routed to the heap so far.
pub fn js_heap_allocated_total() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_allocated_total()
	}
	return 0
}

// Main-thread allocations since any collection, including document scopes.
pub fn js_heap_allocated_since_gc() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_allocated_since_gc()
	}
	return 0
}

// Bytes in live and not yet collected objects.
pub fn js_heap_bytes() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_bytes()
	}
	return 0
}

// Mapped heap pages, live or free.
pub fn js_heap_mapped_bytes() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_mapped_bytes()
	}
	return 0
}

pub fn js_heap_collections() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_collections()
	}
	return 0
}

pub fn js_heap_owns(pointer voidptr) bool {
	$if vox_js_heap ? {
		return C.vox_js_heap_owns(pointer) != 0
	}
	return false
}

// Whether a reference keeps the collected object alive. A document's own
// allocations go with the document.
pub fn js_heap_keeps(pointer voidptr) bool {
	$if vox_js_heap ? {
		return C.vox_js_heap_keeps(pointer) != 0
	}
	return false
}

// Weak slots for collected targets; see js_heap.h.
pub fn js_heap_weak_cell_new(target voidptr) voidptr {
	$if vox_js_heap ? {
		return C.vox_js_heap_weak_cell_new(target)
	}
	return unsafe { nil }
}

pub fn js_heap_weak_cell_read(slot voidptr) voidptr {
	$if vox_js_heap ? {
		return C.vox_js_heap_weak_cell_read(slot)
	}
	return unsafe { nil }
}

pub fn js_heap_weak_cell_epoch() u64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_weak_cell_epoch()
	}
	return 0
}

// The arena's allocations are collected like JavaScript ones (up to eight
// arenas; VOX_JS_HEAP_DOCUMENT=0 turns this off), and contains() recognizes
// them. The next collection after its release frees all of them.
pub fn js_heap_collect_arena(arena &Arena) bool {
	return js_heap_collect_arena_with_reserve(arena, 0)
}

// Allocations after the bounded ordinary arena reserve use the collected heap.
pub fn js_heap_collect_arena_with_reserve(arena &Arena, reserve i64) bool {
	$if vox_js_heap ? {
		if arena.scope == unsafe { nil } { return false }
		return C.vox_js_heap_collect_scope(voidptr(arena.scope), reserve) != 0
	}
	return false
}

// Whether js_heap_collect_arena() made the arena's allocations collected.
pub fn js_heap_routes(arena &Arena) bool {
	return js_heap_routes_arena(arena)
}

fn js_heap_arena_owns(arena &Arena, pointer voidptr) bool {
	$if vox_js_heap ? {
		return C.vox_js_heap_scope_owns(voidptr(arena.scope), pointer) != 0
	}
	return false
}

// Whether released arenas' objects wait for a collection.
pub fn js_heap_has_retired() bool {
	$if vox_js_heap ? {
		return C.vox_js_heap_has_retired() != 0
	}
	return false
}

fn js_heap_routes_arena(arena &Arena) bool {
	$if vox_js_heap ? {
		return C.vox_js_heap_routes_scope(voidptr(arena.scope)) != 0
	}
	return false
}
