@[has_globals]
module platform

import os
import time

$if prealloc {
	$if windows {
		$compile_error('Vox scoped preallocation requires macOS or Linux; use -gc boehm or -gc none on Windows')
	}
	#include <sys/mman.h>
	#include "@DIR/arena_poison_report.h"
	#include "@DIR/arena_page_retirement.h"
}

fn C.vox_note_poisoned_range(start voidptr, end voidptr, label &char)
fn C.vox_install_poison_fault_handler()
fn C.vox_retire_unused_arena_pages(start voidptr, bytes uint) int
fn C.vox_js_heap_remove_block(block voidptr)

// Arenas for -prealloc builds.
//
// V's -prealloc allocator bumps a thread-local block pointer and never frees
// individual allocations. Space comes back only when a whole arena is reset or
// released. An Arena wraps one of V's scoped arenas: entering it routes every
// allocation on this thread into it until the matching leave; reset makes its
// space reusable at once; release returns it to the system. Outside -prealloc
// every operation does nothing and allocations stay with the collector.
//
// Nothing that outlives an arena's reset may point into it. Code that runs
// inside an arena and updates longer-lived state (a cache, a retained map, a
// persistent object) must allocate that state through enter_persistent().
// VOX_ARENA_POISON=1 replaces reset and release with write-protecting the old
// blocks and never reusing them, so any later access to them faults.
// VOX_ARENA_NO_REUSE=label,... does the same for the named arenas only.

// Mirrors of V's VMemoryBlock and VPreallocScope (vlib/builtin/prealloc.c.v),
// read to walk an arena's blocks. verify_prealloc_layout() compares their
// sizes with V's own types. Allocation/free use V's scope API; ThreadScratchScope
// also preserves a newly grown parent's saved link before V detaches a scope.
struct PreallocBlockView {
mut:
	current        &u8                = unsafe { nil }
	stop           &u8                = unsafe { nil }
	start          &u8                = unsafe { nil }
	// Calloc bumps below zero_until skip their memset; V lowers it whenever it
	// rewinds a block. Vox never moves `current` itself.
	zero_until     &u8                = unsafe { nil }
	floor          &u8                = unsafe { nil }
	previous       &PreallocBlockView = unsafe { nil }
	next           &PreallocBlockView = unsafe { nil }
	scope          voidptr
	min_block_size   int
	heap_scope_depth int
	is_scope         bool
	mmap_allocated   bool
	id               int
	mallocs          int
}

struct PreallocScopeView {
mut:
	previous       &PreallocBlockView = unsafe { nil }
	first          &PreallocBlockView = unsafe { nil }
	cleanup_head   voidptr
	saved_next     &PreallocBlockView = unsafe { nil }
	min_address    uint
	max_address    uint
	ranges         voidptr
	ranges_len     int
	ranges_cap     int
	refs           i32
	free_requested i32
	abandoned      i32
	finalized      i32
}

// Current V shares recycled blocks between threads. Access its emitted C
// record so the C compiler supplies field offsets and array capacity; a V-side
// mirror must not guess the private allocator type's layout.
$if prealloc {
	// V keeps recycled blocks in size bins: counts[bin] entries of
	// starts/sizes[bin * slots ..]. The bin and slot counts follow from the
	// emitted field offsets.
	struct C.VPreallocBlockPool {
	mut:
		lock   i32
		bytes  i64
		counts &int
		starts &voidptr
		sizes  &int
	}
	__global C.g_prealloc_block_pool C.VPreallocBlockPool

	fn C.v_prealloc_atomic_cas_i32(pointer &i32, expected int, desired int) int
	fn C.v_prealloc_atomic_store_i32(pointer &i32, value int) int

	fn prealloc_recycle_cache_bins() int {
		bytes := u64(&C.g_prealloc_block_pool.starts) - u64(&C.g_prealloc_block_pool.counts)
		assert bytes > 0 && bytes % sizeof(int) == 0
		return int(bytes / sizeof(int))
	}

	fn prealloc_recycle_cache_slots() int {
		bytes := u64(&C.g_prealloc_block_pool.sizes) - u64(&C.g_prealloc_block_pool.starts)
		assert bytes > 0 && bytes % sizeof(voidptr) == 0
		return int(bytes / sizeof(voidptr))
	}

	// Slots of one size bin.
	fn prealloc_recycle_cache_bin_slots() int {
		bins := prealloc_recycle_cache_bins()
		slots := prealloc_recycle_cache_slots()
		assert slots % bins == 0
		return slots / bins
	}

	fn acquire_prealloc_recycle_cache() &C.VPreallocBlockPool {
		for C.v_prealloc_atomic_cas_i32(&C.g_prealloc_block_pool.lock, 0, 1) == 0 {}
		return unsafe { &C.g_prealloc_block_pool }
	}

	fn release_prealloc_recycle_cache(cache &C.VPreallocBlockPool) {
		C.v_prealloc_atomic_store_i32(unsafe { &cache.lock }, 0)
	}

	// Recycled blocks in one bin.
	fn (cache &C.VPreallocBlockPool) bin_count(bin int) int {
		assert bin >= 0 && bin < prealloc_recycle_cache_bins()
		count := unsafe { cache.counts[bin] }
		assert count >= 0 && count <= prealloc_recycle_cache_bin_slots()
		return count
	}

	// Recycled blocks across all bins.
	fn (cache &C.VPreallocBlockPool) count() int {
		mut total := 0
		for bin in 0 .. prealloc_recycle_cache_bins() { total += cache.bin_count(bin) }
		return total
	}

	fn (cache &C.VPreallocBlockPool) start(bin int, index int) voidptr {
		assert index >= 0 && index < cache.bin_count(bin)
		return unsafe { cache.starts[bin * prealloc_recycle_cache_bin_slots() + index] }
	}

	fn (cache &C.VPreallocBlockPool) size(bin int, index int) int {
		assert index >= 0 && index < cache.bin_count(bin)
		return unsafe { cache.sizes[bin * prealloc_recycle_cache_bin_slots() + index] }
	}
}

// A reset cycle that used at most this many bytes keeps its pages warm. It
// matches the runtime's first scope block, the smallest block an arena has, so
// such a cycle never spills into a later block. Style computation resets font
// scratch arenas once or twice per element; remapping them each time costs a
// syscall and a fresh zero-filled page fault for a few hundred bytes.
const arena_warm_reset_bytes = i64(256 * 1024)
const arena_page_retirement_min_capacity = i64(1024 * 1024)
const keep_oversized_arena_pages = os.getenv('VOX_KEEP_OVERSIZED_ARENA_PAGES') != ''

// Only large arenas whose last cycle wrote beyond the warm allowance remap
// their pages on reset.
fn arena_reset_retires_pages(used i64, capacity i64) bool {
	return used > arena_warm_reset_bytes && capacity >= arena_page_retirement_min_capacity
}

// ArenaUsage describes a chain of arena blocks: bytes handed out by the bump
// allocator and the capacity of the blocks behind them.
pub struct ArenaUsage {
pub:
	used     i64
	capacity i64
	blocks   int
}

struct ArenaThreadState {
mut:
	initialized bool
	poison      bool
	// Labels of arenas poisoned like VOX_ARENA_POISON while others are reused.
	no_reuse []string
	// The main thread's own arena tail while an Arena is entered; nil when the
	// thread allocates from its base arena.
	base_tail                 voidptr
	depth                     int
	owner                     u64
	retained                  &RetainedArena = unsafe { nil }
	current_arena             &Arena         = unsafe { nil }
	retained_allocation_stack []RetainedAllocationEntry
	retained_allocation_depth int
	disable_tracked_persistent_shortcut bool
	trace_tracked_persistent_shortcut bool
	reported_tracked_persistent_shortcut bool
	disable_persistent_scope_jumps bool
	trace_persistent_scope_jumps bool
	reported_persistent_scope_jump bool
}

__global arena_thread_state ArenaThreadState

// Reusable UI arenas belong to their origin thread. Check without initializing
// that ownership from a background font or resource operation.
pub fn arena_thread_is_current() bool {
	if arena_thread_state.initialized {
		return arena_thread_state.owner == u64(C.pthread_self())
	}
	$if macos || linux || windows {
		return C.libweb_v_is_main_thread()
	}
	return false
}

fn arena_state() &ArenaThreadState {
	mut state := unsafe { &arena_thread_state }
	if !state.initialized {
		state.initialized = true
		state.owner = u64(C.pthread_self())
		// First use can occur in raw scratch. Launch settings live for the
		// thread, including when later arenas check their poison labels.
		persistent := enter_persistent()
		state.poison = os.getenv('VOX_ARENA_POISON') == '1'
		no_reuse := os.getenv('VOX_ARENA_NO_REUSE')
		if no_reuse != '' {
			state.no_reuse = no_reuse.split(',')
		}
		$if prealloc {
			if state.poison || state.no_reuse.len > 0 {
				C.vox_install_poison_fault_handler()
			}
		}
		state.disable_tracked_persistent_shortcut = os.getenv('VOX_DISABLE_TRACKED_PERSISTENT_SHORTCUT') != ''
		state.trace_tracked_persistent_shortcut = os.getenv('VOX_TRACKED_PERSISTENT_DIAGNOSTICS') != ''
		state.disable_persistent_scope_jumps = os.getenv('VOX_DISABLE_PERSISTENT_SCOPE_JUMPS') != ''
		state.trace_persistent_scope_jumps = os.getenv('VOX_PERSISTENT_SCOPE_JUMP_DIAGNOSTICS') != ''
		leave_persistent(persistent)
		verify_prealloc_layout()
	}
	$if prealloc {
		if u64(C.pthread_self()) != state.owner {
			panic('platform arenas are used by one thread')
		}
	}
	return state
}

fn verify_prealloc_layout() {
	$if prealloc {
		if sizeof(PreallocBlockView) != sizeof(VMemoryBlock)
			|| sizeof(PreallocScopeView) != sizeof(VPreallocScope)
			|| __offsetof(PreallocBlockView, start) != __offsetof(VMemoryBlock, start)
			|| __offsetof(PreallocBlockView, previous) != __offsetof(VMemoryBlock, previous)
			|| __offsetof(PreallocBlockView, next) != __offsetof(VMemoryBlock, next)
			|| __offsetof(PreallocBlockView, scope) != __offsetof(VMemoryBlock, scope)
			|| __offsetof(PreallocBlockView, is_scope) != __offsetof(VMemoryBlock, is_scope)
			|| __offsetof(PreallocBlockView, mmap_allocated) != __offsetof(VMemoryBlock, mmap_allocated)
			|| __offsetof(PreallocScopeView, first) != __offsetof(VPreallocScope, first)
			|| __offsetof(PreallocScopeView, saved_next) != __offsetof(VPreallocScope, saved_next)
			|| __offsetof(PreallocScopeView, refs) != __offsetof(VPreallocScope, refs) {
			panic('platform arena mirrors do not match V prealloc blocks')
		}
	}
}

// arenas_poisoned reports whether VOX_ARENA_POISON=1 is in effect.
pub fn arenas_poisoned() bool {
	return arena_state().poison
}

fn current_block() voidptr {
	$if prealloc {
		return unsafe { voidptr(g_memory_block) }
	}
	return unsafe { nil }
}

fn set_current_block(block voidptr) {
	$if prealloc {
		unsafe {
			g_memory_block = block
		}
	}
}

// thread_arena_usage walks the calling thread's arena chain, from the current
// block back through enclosing scopes to the thread's base arena. It reports
// zero without -prealloc.
pub fn thread_arena_usage() ArenaUsage {
	return chain_usage(&PreallocBlockView(current_block()), false)
}

fn chain_usage(start &PreallocBlockView, forward bool) ArenaUsage {
	mut used := i64(0)
	mut capacity := i64(0)
	mut blocks := 0
	mut block := unsafe { start }
	for block != unsafe { nil } {
		used += i64(block.current) - i64(block.start)
		capacity += i64(block.stop) - i64(block.start)
		blocks++
		block = if forward { block.next } else { block.previous }
	}
	return ArenaUsage{
		used:     used
		capacity: capacity
		blocks:   blocks
	}
}

// ArenaEntry restores the allocation target that was current before an
// enter call.
pub struct ArenaEntry {
	previous     voidptr
	base         bool
	thread_scope bool
	depth        i32
}

@[heap]
pub struct Arena {
mut:
	scope          &PreallocScopeView = unsafe { nil }
	tail           &PreallocBlockView = unsafe { nil }
	entered        bool
	resets         u64
	label          string
	previous_arena &Arena = unsafe { nil }
	// In idle_trim_arenas: a reset kept warm pages to discard at idle.
	idle_trim_listed bool
}

// Arenas whose last reset kept dirty pages warm for reuse. An idle cleanup
// discards their pages past the cursor (trim_idle_arena_pages()). Platform
// arenas are main-thread-only, and so is this list.
__global idle_trim_arenas []&Arena
// Diagnostics for capture audits: completed idle trims, and the monotonic
// time of the last one.
__global idle_trim_count i64
__global idle_trim_last_ns i64

// new_arena creates an empty arena. Its first block is mapped lazily by the
// system, so an unused arena costs address space rather than memory.
pub fn new_arena(label string) &Arena {
	mut arena := &Arena{
		label: label
	}
	$if prealloc {
		arena.begin_scope()
	}
	return arena
}

fn (mut arena Arena) begin_scope() {
	$if prealloc {
		// Begin the scope from the thread's base arena, then detach it: an
		// arena is only current between enter and leave.
		entry := enter_persistent()
		scope := unsafe { prealloc_scope_begin() }
		unsafe { prealloc_scope_leave(scope) }
		leave_persistent(entry)
		arena.scope = unsafe { &PreallocScopeView(scope) }
		note_arena_scope_label(scope, arena.label)
		arena.tail = arena.scope.first
		// The detached first block is not chained to the block it was begun
		// after, so walks of one arena never reach another.
		arena.tail.previous = unsafe { nil }
		// The shared pool can supply a large dirty mapping for this empty
		// scope. Keep a normal first block's worth warm and discard the
		// unused suffix before the new owner starts allocating into it.
		first := arena.tail
		capacity := i64(first.stop) - i64(first.start)
		if !keep_oversized_arena_pages && first.mmap_allocated
			&& capacity >= arena_page_retirement_min_capacity {
			cold_start := unsafe { first.start + arena_warm_reset_bytes }
			if C.vox_retire_unused_arena_pages(cold_start, uint(capacity - arena_warm_reset_bytes)) != 0 {
				panic('could not retire oversized arena pages')
			}
		}
	}
}

// enter routes this thread's allocations into the arena until leave.
pub fn (mut arena Arena) enter() ArenaEntry {
	$if prealloc {
		mut state := arena_state()
		if arena.entered {
			panic('arena ${arena.label} is already entered')
		}
		previous := current_block()
		remember_current_arena_tail()
		arena.previous_arena = state.current_arena
		state.current_arena = arena
		depth := state.depth
		base := depth <= 0
		if base {
			state.base_tail = previous
		}
		state.depth = if base { 1 } else { depth + 1 }
		arena.entered = true
		set_current_block(arena.tail)
		return ArenaEntry{
			previous: previous
			base:     base
			depth:    i32(depth)
		}
	}
	return ArenaEntry{}
}

// leave restores the allocation target from before the matching enter.
pub fn (mut arena Arena) leave(entry ArenaEntry) {
	$if prealloc {
		mut state := arena_state()
		if !arena.entered {
			panic('arena ${arena.label} is not entered')
		}
		arena.tail = &PreallocBlockView(current_block())
		arena.entered = false
		state.current_arena = arena.previous_arena
		arena.previous_arena = unsafe { nil }
		state.depth = entry.depth
		// Persistent sections may have grown the base chain while this arena
		// was entered. Restore its latest tail, including when entered from a
		// persistent section nested inside another arena.
		set_current_block(if entry.base {
			state.base_tail
		} else {
			latest_arena_block(entry.previous)
		})
		if state.depth == 0 {
			state.base_tail = unsafe { nil }
		}
	}
}

// arena_entered reports whether allocations currently go to an Arena rather
// than the thread's base arena.
pub fn arena_entered() bool {
	$if prealloc {
		return arena_state().depth > 0
	}
	return false
}

// A document arena is a durable owner for retained state, but still needs
// the same short-lived culling and paint-refresh scratch as base allocations.
pub fn transient_arena_entered() bool {
	$if prealloc {
		block := unsafe { &PreallocBlockView(current_block()) }
		if block == unsafe { nil } || !block.is_scope { return false }
		// ThreadScratchScope also enters V scopes without changing Arena.depth.
		if !arena_thread_is_current() { return true }
		state := arena_state()
		if state.retained != unsafe { nil } {
			if block.scope == voidptr(state.retained.arena.scope) { return false }
		}
		return true
	}
	return false
}

// enter_persistent routes allocations to the thread's base arena while an
// arena is entered: retained state such as caches must outlive the arena.
fn persistent_parent_outside_scopes(block &PreallocBlockView, jump_scopes bool) &PreallocBlockView {
	mut parent := unsafe { block }
	for parent != unsafe { nil } && parent.is_scope {
		if jump_scopes && parent.scope != unsafe { nil } {
			scope := unsafe { &PreallocScopeView(parent.scope) }
			// Every block in a V scope has the same descriptor. Its first
			// block is where the linear walk would leave that scope, including
			// the nil link of a detached Arena. Do not use scope.previous:
			// detaching an Arena deliberately changes first.previous.
			if scope.first != unsafe { nil } && scope.first.scope == parent.scope {
				parent = scope.first.previous
				mut state := unsafe { &arena_thread_state }
				if state.initialized && state.trace_persistent_scope_jumps
					&& !state.reported_persistent_scope_jump && state.owner == u64(C.pthread_self()) {
					state.reported_persistent_scope_jump = true
					eprintln('Vox persistent arena: scope parent jump')
				}
				continue
			}
		}
		parent = parent.previous
	}
	return parent
}

pub fn enter_persistent() ArenaEntry {
	$if prealloc {
		// Raw thread scratch scopes retain their parent links, including on
		// workers. Reach their own base without consulting UI arena ownership.
		previous := current_block()
		mut parent := unsafe { &PreallocBlockView(previous) }
		mut thread_state := unsafe { &arena_thread_state }
		// Detached Arenas have no base-parent link. Their current tail can be
		// hundreds of blocks from that nil link, but ownership already proves
		// that the ordinary Arena path below applies. Raw nested scratch scopes
		// have a different scope identity and retain their original parent walk.
		tracked_caller := thread_state.initialized
			&& !thread_state.disable_tracked_persistent_shortcut
			&& thread_state.owner == u64(C.pthread_self())
			&& thread_state.current_arena != unsafe { nil }
			&& parent != unsafe { nil }
			&& parent.scope == voidptr(thread_state.current_arena.scope)
		if tracked_caller {
			if thread_state.trace_tracked_persistent_shortcut
				&& !thread_state.reported_tracked_persistent_shortcut {
				thread_state.reported_tracked_persistent_shortcut = true
				eprintln('Vox persistent arena: tracked caller shortcut')
			}
		} else {
			parent = persistent_parent_outside_scopes(parent, thread_state.initialized
				&& !thread_state.disable_persistent_scope_jumps)
		}
		if parent != unsafe { nil } && voidptr(parent) != previous {
			for parent.next != unsafe { nil } && !parent.next.is_scope {
				parent = parent.next
			}
			set_current_block(parent)
			return ArenaEntry{ previous: previous, thread_scope: true }
		}
		// Workers already allocate in their own base scope. They must not
		// switch the origin thread's entered arena when filling shared caches.
		if arena_thread_state.initialized
			&& arena_thread_state.owner != u64(C.pthread_self()) {
			return ArenaEntry{ base: true }
		}
		mut state := arena_state()
		// Outside an arena, or already in a persistent section whose base tail
		// may have grown since it was saved, allocations already go to the base.
		if state.depth <= 0 {
			return ArenaEntry{
				base: true
			}
		}
		// A retained owner can be entered from a raw thread scratch scope.
		// Its detached arena has no parent link, while base_tail still names
		// that temporary caller. Escape the raw scope before retaining cache
		// metadata, without changing the caller restored by Arena.leave().
		mut base_parent := unsafe { &PreallocBlockView(state.base_tail) }
		if base_parent != unsafe { nil } && base_parent.is_scope {
			base_parent = persistent_parent_outside_scopes(base_parent, !state.disable_persistent_scope_jumps)
			if base_parent != unsafe { nil } {
				for base_parent.next != unsafe { nil } && !base_parent.next.is_scope {
					base_parent = base_parent.next
				}
				remember_current_arena_tail()
				set_current_block(base_parent)
				return ArenaEntry{ previous: previous, thread_scope: true }
			}
		}
		remember_current_arena_tail()
		set_current_block(state.base_tail)
		state.depth = -state.depth
		return ArenaEntry{
			previous: previous
		}
	}
	return ArenaEntry{
		base: true
	}
}

pub fn leave_persistent(entry ArenaEntry) {
	$if prealloc {
		if entry.thread_scope {
			set_current_block(latest_arena_block(entry.previous))
			return
		}
		if entry.base {
			return
		}
		mut state := arena_state()
		// The base arena may have grown a new block meanwhile.
		state.base_tail = current_block()
		state.depth = -state.depth
		set_current_block(latest_arena_block(entry.previous))
	}
}

pub fn enter_persistent_if(enabled bool) ArenaEntry {
	if enabled { return enter_persistent() }
	return ArenaEntry{ base: true }
}

// usage reports the arena's current blocks.
pub fn (arena &Arena) usage() ArenaUsage {
	if arena.scope == unsafe { nil } {
		return ArenaUsage{}
	}
	mut used := i64(0)
	mut blocks := 0
	mut block := arena.scope.first
	for block != unsafe { nil } && block.scope == voidptr(arena.scope) {
		used += i64(block.current) - i64(block.start)
		blocks++
		block = block.next
	}
	$if prealloc {
		return ArenaUsage{
			used:     used
			capacity: i64(unsafe { prealloc_scope_allocated_size(voidptr(arena.scope)) })
			blocks:   blocks
		}
	}
	return ArenaUsage{}
}

pub fn (arena &Arena) reset_count() u64 {
	return arena.resets
}

// Idle maintenance may discard the warm pages of an empty reusable arena.
// An entered arena or one with any live allocation keeps all of its payload.
// Reset/release remains the boundary that invalidates pointers, not this call.
pub fn (arena &Arena) trim_empty_pages() bool {
	$if prealloc {
		if arena.scope == unsafe { nil } || arena.entered || arena.usage().used != 0 {
			return false
		}
		mut block := arena.scope.first
		for block != unsafe { nil } && block.scope == voidptr(arena.scope) {
			if block.mmap_allocated && C.vox_retire_unused_arena_pages(block.start,
				uint(block.stop) - uint(block.start)) != 0 {
				panic('could not trim empty arena pages')
			}
			block = block.next
		}
		return true
	}
	return false
}

// Discard complete pages beyond each block's allocation cursor. Live payload,
// cursor positions, block links, and capacity remain valid for retained readers
// and future allocations. Call only on the owning thread between arena entries.
pub fn (arena &Arena) trim_unused_pages() bool {
	$if prealloc {
		if !arena_thread_is_current() || arena.scope == unsafe { nil } || arena.entered {
			return false
		}
		verify_prealloc_layout()
		mut block := arena.scope.first
		for block != unsafe { nil } && block.scope == voidptr(arena.scope) {
			if uint(block.current) < uint(block.start) || uint(block.current) > uint(block.stop) {
				panic('invalid arena allocation cursor')
			}
			if block.mmap_allocated && C.vox_retire_unused_arena_pages(block.current,
				uint(block.stop) - uint(block.current)) != 0 {
				panic('could not trim unused arena pages')
			}
			block = block.next
		}
		return true
	}
	return false
}

// Discards the pages that reset arenas kept warm, and the main thread's base
// arena pages past its cursor. Live data and every cursor stay valid; the
// next use faults zero pages back in.
fn trim_idle_arena_pages() {
	$if prealloc {
		if !arena_thread_is_current() { return }
		verify_prealloc_layout()
		idle_trim_count++
		idle_trim_last_ns = time.sys_mono_now()
		for arena in idle_trim_arenas {
			mut listed := unsafe { arena }
			listed.idle_trim_listed = false
			if listed.scope != unsafe { nil } && !listed.entered { listed.trim_unused_pages() }
		}
		idle_trim_arenas.clear()
		block := &PreallocBlockView(current_block())
		if block != unsafe { nil } && !block.is_scope && block.mmap_allocated
			&& uint(block.current) >= uint(block.start) && uint(block.current) <= uint(block.stop) {
			if C.vox_retire_unused_arena_pages(block.current, uint(block.stop) - uint(block.current)) != 0 {
				panic('could not trim the base arena')
			}
		}
	}
}

fn trim_thread_arena_recycle_pages() {
	$if prealloc {
		verify_prealloc_layout()
		// Hold the allocator's own lock while retiring detached pages. Another
		// thread must not take a pooled block until its remapping is complete.
		cache := acquire_prealloc_recycle_cache()
		defer { release_prealloc_recycle_cache(cache) }
		// The metadata stays warm while only the detached payload pages retire.
		for bin in 0 .. prealloc_recycle_cache_bins() {
			for index in 0 .. cache.bin_count(bin) {
				if C.vox_retire_unused_arena_pages(cache.start(bin, index), uint(cache.size(bin, index))) != 0 {
					panic('could not trim recycled arena pages')
				}
			}
		}
	}
}

// reset makes the arena's space reusable. Every pointer into it becomes
// invalid. The arena keeps the blocks that cover a quarter more than its
// high-water mark, so steady reuse maps nothing new.
pub fn (mut arena Arena) reset() {
	$if prealloc {
		if arena.entered {
			panic('arena ${arena.label} is reset while entered')
		}
		arena.resets++
		mut state := arena_state()
		if state.poison || arena.label in state.no_reuse {
			arena.poison_blocks()
			arena.begin_scope()
			return
		}
		usage := arena.usage()
		scope := voidptr(arena.scope)
		// Reentering rewinds every kept block; leaving detaches the scope again.
		if !unsafe { prealloc_scope_reenter(scope, int(usage.used + usage.used / 4)) } {
			panic('arena ${arena.label} could not be reset')
		}
		unsafe { prealloc_scope_leave(scope) }
		arena.tail = arena.scope.first
		arena.tail.previous = unsafe { nil }
		// Large high-water buffers can stay unused for the rest of a page.
		// Keep their virtual capacity for reuse without retaining dirty payload
		// pages. Small working arenas retain their warm backing pages, and so
		// does a cycle that used at most a scope block: its writes fit in the
		// first block, so remapping would only fault the same pages back in.
		if arena_reset_retires_pages(usage.used, arena.usage().capacity) {
			mut block := arena.scope.first
			for block != unsafe { nil } && block.scope == scope {
				if block.mmap_allocated && C.vox_retire_unused_arena_pages(block.start,
					uint(block.stop) - uint(block.start)) != 0 {
					panic('could not retire empty arena pages')
				}
				block = block.next
			}
		} else if !arena.idle_trim_listed {
			arena.idle_trim_listed = true
			persistent := enter_persistent()
			idle_trim_arenas << &arena
			leave_persistent(persistent)
		}
	}
}

// release returns the arena's blocks to the system. The arena must not be
// entered or used afterwards.
pub fn (mut arena Arena) release() {
	$if prealloc {
		if arena.scope == unsafe { nil } {
			return
		}
		if arena.entered {
			panic('arena ${arena.label} is released while entered')
		}
		if arena.idle_trim_listed {
			arena.idle_trim_listed = false
			for index, listed in idle_trim_arenas {
				if voidptr(listed) == voidptr(&arena) {
					idle_trim_arenas.delete(index)
					break
				}
			}
		}
		mut state := arena_state()
		if state.poison || arena.label in state.no_reuse {
			arena.poison_blocks()
		} else {
			unsafe { prealloc_scope_free_after(voidptr(arena.scope)) }
		}
		arena.scope = unsafe { nil }
		arena.tail = unsafe { nil }
	}
}

// Write-protect every block and abandon them with their scope.
fn (mut arena Arena) poison_blocks() {
	poison_prealloc_scope(arena.scope, arena.label)
	arena.scope = unsafe { nil }
	arena.tail = unsafe { nil }
}

fn poison_prealloc_scope(scope &PreallocScopeView, label string) {
	$if prealloc {
		mut block := scope.first
		for block != unsafe { nil } && block.scope == voidptr(scope) {
			$if vox_js_heap ? {
				// Abandoning an arena leaves its mappings in place. Remove
				// their roots before the collector can scan protected pages.
				C.vox_js_heap_remove_block(block)
			}
			size := uint(i64(block.stop) - i64(block.start))
			if block.mmap_allocated && unsafe { C.mprotect(block.start, size, C.PROT_NONE) } == 0 {
				$if linux {
					// Discard the backing pages while preserving the inaccessible
					// mapping. Poisoning must not touch previously unused pages.
					C.vox_retire_unused_arena_pages(block.start, size)
				}
				C.vox_note_poisoned_range(block.start, block.stop, label.str)
			} else {
				// Suballocated blocks cannot be protected without affecting
				// other allocations. Overwrite those blocks in place.
				unsafe { vmemset(block.start, 0xa5, int(size)) }
			}
			block = block.next
		}
		unsafe { prealloc_scope_abandon(voidptr(scope)) }
	}
}

// contains reports whether `pointer` lies in one of the arena's blocks.
pub fn (arena &Arena) contains(pointer voidptr) bool {
	if arena.scope == unsafe { nil } {
		return false
	}
	$if prealloc {
		if unsafe { prealloc_scope_owns(voidptr(arena.scope), pointer) } { return true }
		return js_heap_arena_owns(arena, pointer)
	}
	return false
}

// Conservatively scan complete machine words for pointers into a settled
// arena. Read its address envelope once: most style words are scalars or point
// into other storage. Values inside the envelope still need the exact block
// ownership check, since separately mapped arena blocks can have gaps.
// The caller supplies a readable, pointer-aligned buffer of at least size
// bytes, and must not grow, reset or release the arena during this scan.
@[unsafe]
pub fn (arena &Arena) contains_any_word(start voidptr, size int) bool {
	if arena.scope == unsafe { nil } || start == unsafe { nil } || size < int(sizeof(voidptr)) {
		return false
	}
	$if prealloc {
		lower, upper := unsafe { prealloc_scope_address_range(voidptr(arena.scope)) }
		if lower >= upper { return false }
		words := unsafe { &voidptr(start) }
		for index in 0 .. size / int(sizeof(voidptr)) {
			pointer := unsafe { words[index] }
			address := uint(pointer)
			if address >= lower && address < upper && arena.contains(pointer) {
				return true
			}
		}
	}
	return false
}
