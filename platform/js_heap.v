module platform

// Collected heap for JavaScript-time allocations (`-d vox_js_heap`, -prealloc
// only; see js_heap.h). Without the define every function is inert.
$if vox_js_heap ? {
	#flag -DGC_THREADS=1 -DTHREAD_LOCAL_ALLOC=1 -DPARALLEL_MARK=1 -DUSE_MMAP=1 -DUSE_MUNMAP=1
	#flag -DALL_INTERIOR_POINTERS=1 -DGC_BUILTIN_ATOMIC=1 -DHBLKSIZE=16384
	#flag -I @VEXEROOT/thirdparty/libgc/include
	#flag @VEXEROOT/thirdparty/libgc/gc.o
	#flag @VMODROOT/platform/js_heap.o
	#include "@VMODROOT/platform/js_heap.h"
}

fn C.vox_js_heap_enter() int
fn C.vox_js_heap_leave(entered int)
fn C.vox_js_heap_collect() i64
fn C.vox_js_heap_enabled() int
fn C.vox_js_heap_bytes() i64
fn C.vox_js_heap_mapped_bytes() i64
fn C.vox_js_heap_collections() i64
fn C.vox_js_heap_owns(pointer voidptr) int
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

// Frees unreachable collected objects. Call only when no JavaScript runs and
// no worker holds the only reference to a main-thread object.
pub fn js_heap_collect() i64 {
	$if vox_js_heap ? {
		return C.vox_js_heap_collect()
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
