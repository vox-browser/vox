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

fn C.vox_js_heap_label_scope(scope voidptr, label &char, length int)

// Diagnostic: names a scope in VOX_CAPTURE_ARENA_BLOCKS_PATH block dumps.
@[inline]
fn note_arena_scope_label(scope voidptr, label string) {
	$if vox_js_heap ? {
		C.vox_js_heap_label_scope(scope, &char(label.str), label.len)
	}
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
		mut existing := os.read_file(path) or { '' }
		existing += lines.join('\n') + '\n'
		os.write_file(path, existing) or {}
	}
}
