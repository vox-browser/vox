module platform

// Arena totals for memory audits. Without -prealloc both report zero.
pub struct ArenaCensus {
pub:
	// The calling thread's chain, from its current block back to its base arena.
	thread ArenaUsage
	// Released scope blocks the runtime keeps for reuse by any thread.
	recycled_block_bytes i64
	recycled_blocks      int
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
		}
	}
	return ArenaCensus{}
}
