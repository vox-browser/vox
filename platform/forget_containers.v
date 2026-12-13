module platform

// V's map.clear() zeroes keys but not values, and permanent memory is never
// freed: a cleared table's buffers keep pointing at what it held, and the
// collector, which scans permanent memory, keeps all of it alive.
struct MapView {
	key_bytes       int
	value_bytes     int
	even_index      u32
	cached_hashbits u8
	shift           u8
	key_values      DenseArrayView
	metas           &u32 = unsafe { nil }
	extra_metas     u32
}

struct DenseArrayView {
	key_bytes   int
	value_bytes int
	cap         int
	len         int
	deletes     u32
	all_deleted &u8 = unsafe { nil }
	keys        &u8 = unsafe { nil }
	values      &u8 = unsafe { nil }
}

// The current C backend stores a pointer to the map data. The legacy backend
// embeds the same prefix in the map record. The alignment bytes appended to
// the v3 prefix and dense array occupy padding in the legacy layout.
fn map_storage[K, V](mut m map[K]V) &MapView {
	unsafe {
		if sizeof(m) == sizeof(voidptr) {
			return *(&&MapView(&m))
		}
		return &MapView(&m)
	}
}

// Empties a map and zeroes the buffers it had, including deleted tail slots.
pub fn forget_map[K, V](mut m map[K]V) {
	view := map_storage(mut m)
	if view == unsafe { nil } { return }
	if view.key_values.values != unsafe { nil } && view.key_values.cap > 0 {
		unsafe { vmemset(view.key_values.values, 0, view.key_values.value_bytes * view.key_values.cap) }
	}
	m.clear()
}

// Empties an array and zeroes the buffer it had.
pub fn forget_array[T](mut a []T) {
	if a.cap > 0 && a.data != unsafe { nil } {
		unsafe { vmemset(a.data, 0, a.cap * int(sizeof(T))) }
	}
	a = []T{}
}
