module libjs

// An open-addressing table from 64-bit key hashes to positions, for the
// lookup caches (own-property hints, complete key indexes, binding hints).
// They already hash their keys; V's map hashed the hash again and probed
// its own buckets, the costliest step of a cached lookup.
struct PositionTable {
mut:
	keys      []u64
	positions []i32 // -1 marks an empty slot.
	count     int
}

const position_table_initial_capacity = 16

@[direct_array_access; inline]
fn (table &PositionTable) get(key u64) ?int {
	if table.count == 0 { return none }
	mask := u64(table.keys.len - 1)
	mut slot := (key ^ (key >> 31)) & mask
	for {
		position := table.positions[slot]
		if position < 0 { return none }
		if table.keys[slot] == key { return int(position) }
		slot = (slot + 1) & mask
	}
	return none
}

@[direct_array_access]
fn (mut table PositionTable) set(key u64, position int) {
	if (table.count + 1) * 4 > table.keys.len * 3 { table.grow() }
	mask := u64(table.keys.len - 1)
	mut slot := (key ^ (key >> 31)) & mask
	for {
		current := table.positions[slot]
		if current < 0 {
			table.keys[slot] = key
			table.positions[slot] = i32(position)
			table.count++
			return
		}
		if table.keys[slot] == key {
			table.positions[slot] = i32(position)
			return
		}
		slot = (slot + 1) & mask
	}
}

fn (mut table PositionTable) grow() {
	capacity := if table.keys.len == 0 { position_table_initial_capacity } else { table.keys.len * 2 }
	old_keys := table.keys
	old_positions := table.positions
	table.allocate_storage(capacity)
	for slot, position in old_positions {
		if position >= 0 { table.set(old_keys[slot], int(position)) }
	}
}

fn (mut table PositionTable) allocate_storage(capacity int) {
	table.keys = []u64{len: capacity}
	table.positions = []i32{len: capacity, init: -1}
	table.count = 0
}

// Reserve a complete index in one allocation per column. Keep nearby capacities
// across rebuilds so insert/delete cycles do not repeatedly resize the table.
fn (mut table PositionTable) reset_for_entries(entries int) {
	if entries == 0 && table.keys.len == 0 { return }
	mut capacity := position_table_initial_capacity
	for entries * 4 > capacity * 3 {
		capacity *= 2
	}
	if table.keys.len < capacity || table.keys.len > capacity * 2 {
		table.allocate_storage(capacity)
		return
	}
	if table.count > 0 {
		unsafe {
			vmemset(table.keys.data, 0, table.keys.len * int(sizeof(u64)))
			vmemset(table.positions.data, 0xff, table.positions.len * int(sizeof(i32)))
		}
	}
	table.count = 0
}

fn (mut table PositionTable) clear() {
	table.keys = []u64{}
	table.positions = []i32{}
	table.count = 0
}
