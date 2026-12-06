module libjs

import os

const index_native_pending_keys = os.getenv('VOX_LIBJS_NATIVE_INDEX_PENDING_KEYS') != '0'

struct NativePendingKeyBucket {
mut:
	keys []string
	start int
	needs_sort bool
}

@[heap]
struct NativePendingKeyIndex {
mut:
	buckets [257]NativePendingKeyBucket
}

// Update the index in the same allocation scope as the pending map. Batch
// selection can then borrow it safely from a temporary compiler workspace.
fn (mut cache NativeCodeCache) set_pending_executable(key string, executable &Executable) {
	before := cache.pending.len
	cache.pending[key] = executable
	if !index_native_pending_keys || native_sort_all_pending_keys || cache.pending.len == before
		|| cache.stats.pending_index_recoveries != 0 {
		return
	}
	if cache.pending_key_index != unsafe { nil } {
		cache.pending_key_index.add(key)
	} else if cache.pending.len > 2 * native_batch_receipt_limit {
		mut index := &NativePendingKeyIndex{}
		for pending in cache.pending.keys() {
			index.add(pending)
		}
		cache.pending_key_index = index
		if diagnose_native_compiler_preamble {
			write_native_compiler_diagnostic('indexed ${cache.pending.len} pending keys')
		}
	}
}

// The pending map owns the work. Retire its auxiliary index after it
// disagrees with the map so later batches can use the ordinary selector.
fn (mut cache NativeCodeCache) abandon_pending_key_index() bool {
	if cache.pending_key_index == unsafe { nil } { return false }
	cache.pending_key_index = unsafe { nil }
	cache.stats.pending_index_recoveries++
	return true
}

fn (mut cache NativeCodeCache) remove_pending_executable(key string) {
	cache.pending.delete(key)
	if cache.pending_key_index != unsafe { nil } {
		cache.pending_key_index.remove(key)
	}
}

fn (mut index NativePendingKeyIndex) add(key string) {
	mut bucket := &index.buckets[native_batch_key_prefix(key)]
	if bucket.start != 0 {
		bucket.keys.delete_many(0, bucket.start)
		bucket.start = 0
	}
	bucket.keys << key.clone()
	bucket.needs_sort = true
}

fn (mut index NativePendingKeyIndex) remove(key string) {
	mut bucket := &index.buckets[native_batch_key_prefix(key)]
	if bucket.start < bucket.keys.len && bucket.keys[bucket.start] == key {
		bucket.start++
		if bucket.start == bucket.keys.len {
			bucket.keys.clear()
			bucket.start = 0
			bucket.needs_sort = false
		}
		return
	}
	// Hot batches can choose a key from anywhere in the pending queue.
	for i in bucket.start .. bucket.keys.len {
		if bucket.keys[i] == key {
			bucket.keys.delete(i)
			return
		}
	}
}

fn (mut cache NativeCodeCache) pending_batch_candidates() []string {
	if cache.pending_key_index == unsafe { nil } {
		return native_pending_batch_candidates(cache.pending.keys())
	}
	mut candidates := []string{cap: native_batch_receipt_limit}
	mut index := cache.pending_key_index
	for prefix in 0 .. index.buckets.len {
		mut bucket := &index.buckets[prefix]
		if bucket.needs_sort {
			// add() compacted any previously consumed prefix.
			bucket.keys.sort()
			bucket.needs_sort = false
		}
		for i in bucket.start .. bucket.keys.len {
			candidates << bucket.keys[i]
			if candidates.len == native_batch_receipt_limit { return candidates }
		}
	}
	return candidates
}
