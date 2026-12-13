module libjs

// The ordered collection owns the entries. This table stores only the hash
// and the head of each collision chain, with zero denoting an empty slot.
struct KeyedCollectionBucket {
mut:
	hash u64
	head int
}

struct KeyedCollectionIndex {
mut:
	buckets []KeyedCollectionBucket
	count   int
}

@[inline]
fn keyed_collection_bucket_start(hash u64, mask int) int {
	mixed := (hash ^ (hash >> 33)) * u64(0xff51afd7ed558ccd)
	return int((mixed ^ (mixed >> 33)) & u64(mask))
}

// There is always an empty slot because insertion caps the load at 75%.
@[direct_array_access; inline]
fn (index &KeyedCollectionIndex) bucket(hash u64) int {
	mask := index.buckets.len - 1
	mut slot := keyed_collection_bucket_start(hash, mask)
	for index.buckets[slot].head != 0 && index.buckets[slot].hash != hash {
		slot = (slot + 1) & mask
	}
	return slot
}

@[direct_array_access; inline]
fn (index &KeyedCollectionIndex) get(hash u64) int {
	if index.count == 0 { return 0 }
	return index.buckets[index.bucket(hash)].head
}

@[direct_array_access]
fn (mut index KeyedCollectionIndex) set(hash u64, head int) {
	mut slot := 0
	if index.buckets.len == 0 {
		index.buckets = []KeyedCollectionBucket{len: 8}
		slot = index.bucket(hash)
	} else {
		slot = index.bucket(hash)
		if index.buckets[slot].head != 0 {
			index.buckets[slot].head = head
			return
		}
		if index.count == index.buckets.len - index.buckets.len / 4 {
			index.grow()
			slot = index.bucket(hash)
		}
	}
	index.buckets[slot] = KeyedCollectionBucket{hash: hash, head: head}
	index.count++
}

@[direct_array_access]
fn (mut index KeyedCollectionIndex) grow() {
	old := index.buckets
	index.buckets = []KeyedCollectionBucket{len: old.len * 2}
	for bucket in old {
		if bucket.head != 0 {
			index.buckets[index.bucket(bucket.hash)] = bucket
		}
	}
}

// Move entries whose probe sequence crosses the hole. The distances use
// the table mask so that deletion also repairs clusters across slot zero.
@[direct_array_access]
fn (mut index KeyedCollectionIndex) delete(hash u64) {
	mut hole := index.bucket(hash)
	mask := index.buckets.len - 1
	mut slot := (hole + 1) & mask
	for index.buckets[slot].head != 0 {
		entry := index.buckets[slot]
		start := keyed_collection_bucket_start(entry.hash, mask)
		if ((hole - start) & mask) < ((slot - start) & mask) {
			index.buckets[hole] = entry
			hole = slot
		}
		slot = (slot + 1) & mask
	}
	index.buckets[hole] = KeyedCollectionBucket{}
	index.count--
}

fn (mut index KeyedCollectionIndex) clear() {
	if index.count != 0 {
		unsafe { vmemset(index.buckets.data, 0, index.buckets.len * int(sizeof(KeyedCollectionBucket))) }
		index.count = 0
	}
}
