module platform

#include "@DIR/thread_scratch_leases.h"

@[typedef]
struct C.VoxThreadScratchLease {
mut:
	scope voidptr
	suspended voidptr
	label &u8
	label_len i64
	generation u64
	active i32
	entered i32
	poison i32
}

fn C.vox_thread_scratch_acquire() &C.VoxThreadScratchLease
fn C.vox_thread_scratch_poison_enabled(&u8, i64) i32
fn C.vox_thread_scratch_cached_poison_enabled(&u8, i64) i32

// Short-lived synchronous work on the calling thread. No V allocation made
// inside this scope may escape it; native APIs must copy the inputs they keep.
// Unlike the reusable UI arenas this scope is also usable by fetch workers.
pub struct ThreadScratchScope {
	lease &C.VoxThreadScratchLease = unsafe { nil }
	generation u64
}

// The detached scope has no thread-local allocation target. After a channel
// handoff, the recipient may adopt it once as a retained arena.
pub struct DetachedThreadScratch {
mut:
	scope &PreallocScopeView = unsafe { nil }
	poison bool
}

pub fn begin_thread_scratch(label string) ThreadScratchScope {
	$if prealloc {
		verify_prealloc_layout()
		mut lease := C.vox_thread_scratch_acquire()
		lease.label = label.str
		lease.label_len = label.len
		lease.poison = C.vox_thread_scratch_cached_poison_enabled(label.str, label.len)
		if lease.poison != 0 { C.vox_install_poison_fault_handler() }
		remember_current_arena_tail()
		lease.scope = unsafe { prealloc_scope_begin() }
		note_arena_scope_label(lease.scope, label)
		lease.entered = 1
		return ThreadScratchScope{lease:lease, generation:lease.generation}
	}
	return ThreadScratchScope{}
}

// Restore the caller's allocation target while keeping temporary bytes alive,
// allowing an error message to be copied out before finish() frees them.
pub fn (scratch ThreadScratchScope) leave() {
	$if prealloc {
		mut lease := scratch.lease
		if lease == unsafe { nil } || lease.active == 0 || lease.generation != scratch.generation { return }
		if lease.entered != 0 {
			// A retained allocation can grow this scope's parent while the
			// temporary scope is active. V's unlink restores saved_next from
			// begin(), which would discard that new parent chain. Preserve the
			// current sibling when it belongs to the parent rather than us.
			mut scope := unsafe { &PreallocScopeView(lease.scope) }
			parent := scope.previous
			if parent != unsafe { nil } {
				next := parent.next
				if next != unsafe { nil } && next.is_scope == parent.is_scope
					&& next.scope == parent.scope {
					scope.saved_next = next
				}
			}
			unsafe { prealloc_scope_leave(lease.scope) }
			set_current_block(latest_arena_block(current_block()))
			lease.entered = 0
		}
	}
}

// Temporarily restore the caller while retaining the scratch allocations.
// Resume on the same thread after any intervening caller allocations.
pub fn (scratch ThreadScratchScope) suspend() {
	$if prealloc {
		mut lease := scratch.lease
		if lease == unsafe { nil } || lease.active == 0 || lease.generation != scratch.generation
			|| lease.entered == 0 {
			return
		}
		block := unsafe { &PreallocBlockView(current_block()) }
		assert block.scope == lease.scope
		lease.suspended = voidptr(block)
		scratch.leave()
	}
}

pub fn (scratch ThreadScratchScope) resume() {
	$if prealloc {
		mut lease := scratch.lease
		if lease == unsafe { nil } || lease.active == 0 || lease.generation != scratch.generation
			|| lease.suspended == unsafe { nil } {
			return
		}
		remember_current_arena_tail()
		mut scope := unsafe { &PreallocScopeView(lease.scope) }
		parent := unsafe { &PreallocBlockView(current_block()) }
		scope.saved_next = parent.next
		unsafe { prealloc_scope_resume(lease.scope, lease.suspended) }
		lease.suspended = unsafe { nil }
		lease.entered = 1
	}
}

// rewind discards everything allocated in the scope and enters it again with
// the blocks it already has. A worker that handles many items one at a time
// reuses that memory instead of creating and freeing an arena block per item:
// each block is registered under a process-wide lock, which several such
// workers otherwise contend for, with each other and with the main thread.
// Returns false when the scope cannot be reused (poisoned, suspended or not
// active); the caller then finishes it and begins another.
pub fn (scratch ThreadScratchScope) rewind() bool {
	$if prealloc {
		mut lease := scratch.lease
		if lease == unsafe { nil } || lease.active == 0 || lease.generation != scratch.generation
			|| lease.poison != 0 || lease.suspended != unsafe { nil } {
			return false
		}
		scratch.leave()
		remember_current_arena_tail()
		keep := unsafe { prealloc_scope_allocated_size(lease.scope) }
		if !unsafe { prealloc_scope_reenter(lease.scope, int(keep)) } { return false }
		lease.entered = 1
	}
	return true
}

pub fn (scratch ThreadScratchScope) finish() {
	$if prealloc {
		mut lease := scratch.lease
		if lease == unsafe { nil } || lease.active == 0 || lease.generation != scratch.generation { return }
		scratch.leave()
		if lease.poison != 0 {
			label := unsafe { tos(lease.label, int(lease.label_len)) }
			poison_prealloc_scope(&PreallocScopeView(lease.scope), label)
		} else {
			unsafe { prealloc_scope_free_after(lease.scope) }
		}
		clear_thread_scratch_lease(mut lease)
	}
}

pub fn (scratch ThreadScratchScope) detach() DetachedThreadScratch {
	$if prealloc {
		mut lease := scratch.lease
		if lease == unsafe { nil } || lease.active == 0 || lease.generation != scratch.generation {
			return DetachedThreadScratch{}
		}
		scratch.leave()
		mut scope := unsafe { &PreallocScopeView(lease.scope) }
		scope.first.previous = unsafe { nil }
		poison := lease.poison != 0
		clear_thread_scratch_lease(mut lease)
		return DetachedThreadScratch{scope: scope, poison: poison}
	}
	return DetachedThreadScratch{}
}

pub fn (detached DetachedThreadScratch) capacity() i64 {
	$if prealloc {
		if detached.scope != unsafe { nil } {
			return i64(unsafe { prealloc_scope_allocated_size(voidptr(detached.scope)) })
		}
	}
	return 0
}

// Retire an unadopted scope from whichever thread owns its handoff token.
pub fn (mut detached DetachedThreadScratch) discard(label string) {
	$if prealloc {
		if detached.scope == unsafe { nil } { return }
		if detached.poison {
			poison_prealloc_scope(detached.scope, label)
		} else {
			unsafe { prealloc_scope_free_after(voidptr(detached.scope)) }
		}
		detached.scope = unsafe { nil }
	}
}

pub fn (mut detached DetachedThreadScratch) adopt(label string) &RetainedArena {
	$if prealloc {
		if detached.scope == unsafe { nil } { return unsafe { null_reference[RetainedArena]() } }
		_ = arena_state()
		persistent := enter_persistent()
		defer { leave_persistent(persistent) }
		scope := detached.scope
		detached.scope = unsafe { nil }
		mut tail := scope.first
		for tail.next != unsafe { nil } && tail.next.scope == voidptr(scope) {
			tail = tail.next
		}
		return &RetainedArena{
			arena: &Arena{
				label: label.clone()
				scope: scope
				tail: tail
			}
		}
	}
	return unsafe { null_reference[RetainedArena]() }
}

fn clear_thread_scratch_lease(mut lease C.VoxThreadScratchLease) {
	lease.scope = unsafe { nil }
	lease.suspended = unsafe { nil }
	lease.label = unsafe { nil }
	lease.label_len = 0
	lease.active = 0
}
