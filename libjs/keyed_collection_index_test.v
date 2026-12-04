module libjs

fn test_keyed_collection_index_repairs_a_wrapped_probe_chain() {
	mut index := KeyedCollectionIndex{}
	mut keys := []u64{}
	for hash in u64(0) .. 256 {
		if keyed_collection_bucket_start(hash, 7) == 7 { keys << hash }
		if keys.len == 5 { break }
	}
	assert keys.len == 5
	for position, hash in keys { index.set(hash, position + 1) }
	index.delete(keys[0])
	index.delete(keys[2])
	assert index.get(keys[0]) == 0 && index.get(keys[2]) == 0
	assert index.get(keys[1]) == 2 && index.get(keys[3]) == 4 && index.get(keys[4]) == 5
	index.set(keys[2], 12)
	assert index.count == 4 && index.get(keys[2]) == 12
}

fn test_keyed_collection_index_grows_and_reuses_storage_after_clear() {
	mut index := KeyedCollectionIndex{}
	for position in 0 .. 1024 {
		index.set(u64(position) << 46, position + 1)
	}
	for position in 0 .. 1024 {
		hash := u64(position) << 46
		assert index.get(hash) == position + 1
		if position % 3 == 0 { index.delete(hash) }
	}
	for position in 0 .. 1024 {
		assert index.get(u64(position) << 46) == if position % 3 == 0 { 0 } else { position + 1 }
	}
	capacity := index.buckets.len
	index.clear()
	assert index.count == 0 && index.buckets.len == capacity
	index.set(0, 9)
	assert index.get(0) == 9
	assert index.get(u64(1023) << 46) == 0
}
