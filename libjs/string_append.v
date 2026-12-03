module libjs

import sync.stdatomic

const string_append_min_length = 64

// A long sequence of single-unit appends can grow geometrically while each
// JS string retains its own immutable prefix and exact visible length.
fn append_single_code_unit(left Utf16String, unit u16) ?&PrimitiveString {
	length := left.len()
	if length >= max_int / 2 { return none }
	count := length + 1
	if left.storage_ != unsafe { nil } && left.storage_.append_capacity >= count {
		// Only the latest prefix can claim its next slot. An append from an
		// older prefix forks through the ordinary exact-size concatenation.
		storage := left.storage_
		if !stdatomic.compare_and_swap_u64(&storage.append_count, u64(length), u64(count)) { return none }
		unsafe { left.units[length] = unit }
		return &PrimitiveString{utf16: Utf16String{...left, count: count}}
	}
	capacity := count + count / 2
	units := alloc_utf16_units(capacity)
	unsafe {
		vmemcpy(units, left.units, length * int(sizeof(u16)))
		units[length] = unit
	}
	storage := &Utf16Storage{append_capacity: capacity, append_count: u64(count)}
	return &PrimitiveString{utf16: Utf16String{storage_: storage, units: units, count: count}}
}
