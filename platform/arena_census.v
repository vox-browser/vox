@[has_globals]
module platform

import os

// Arena totals for memory audits. Without -prealloc both report zero.
pub struct ArenaCensus {
pub:
	// The calling thread's chain, from its current block back to its base arena.
	thread ArenaUsage
	// Released scope blocks the runtime keeps for reuse by any thread.
	recycled_block_bytes i64
	recycled_blocks      int
	// The collected JavaScript heap (`-d vox_js_heap`), excluding free pages.
	js_heap_bytes       i64
	js_heap_mapped      i64
	js_heap_collections i64
}

pub fn arena_census() ArenaCensus {
	$if prealloc {
		mut cache := acquire_prealloc_recycle_cache()
		bytes := cache.bytes
		count := cache.count
		release_prealloc_recycle_cache(cache)
		return ArenaCensus{
			thread:               thread_arena_usage()
			recycled_block_bytes: bytes
			recycled_blocks:      count
			js_heap_bytes:        js_heap_bytes()
			js_heap_mapped:       js_heap_mapped_bytes()
			js_heap_collections:  js_heap_collections()
		}
	}
	return ArenaCensus{}
}

// The runtime scope behind an arena, as allocation samplers report it.
pub fn (arena &Arena) scope_address() u64 {
	return u64(voidptr(arena.scope))
}

const record_arena_scope_labels = os.getenv('VOX_CAPTURE_ARENA_BLOCKS_PATH') != ''

__global arena_scope_labels map[u64]string

// Diagnostic: the label of the platform Arena that last began at a scope
// address (main thread only, like platform Arenas).
fn note_arena_scope_label(scope voidptr, label string) {
	if !record_arena_scope_labels { return }
	persistent := enter_persistent()
	defer { leave_persistent(persistent) }
	arena_scope_labels[u64(scope)] = label.clone()
}

fn C.vox_js_heap_dump_blocks(path &char) int

// Diagnostic: writes every registered arena block ("block START STOP CURRENT",
// `-d vox_js_heap` only) and every recycled pool block ("pool START SIZE").
pub fn dump_arena_blocks(path string) {
	$if vox_js_heap ? {
		C.vox_js_heap_dump_blocks(&char(path.str))
	}
	$if prealloc {
		mut lines := []string{}
		mut cache := acquire_prealloc_recycle_cache()
		for index in 0 .. cache.count {
			lines << 'pool ${cache.start(index)} ${cache.size(index)}'
		}
		release_prealloc_recycle_cache(cache)
		for scope, label in arena_scope_labels {
			lines << 'label 0x${scope:x} ${label}'
		}
		mut existing := os.read_file(path) or { '' }
		existing += lines.join('\n') + '\n'
		os.write_file(path, existing) or {}
	}
}
