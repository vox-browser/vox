module libjs

import sync.stdatomic

const string_append_min_length = 64
const string_append_max_tail_length = 8

@[inline]
fn (text &PrimitiveString) has_append_tail() bool {
	return text.utf16.storage_ != unsafe { nil } && text.utf16.storage_.append_capacity != 0
}

@[inline]
fn (text &PrimitiveString) claim_short_tail() bool {
	if text.has_append_tail() { return true }
	if !text.may_grow_tail { return false }
	mut claimed := unsafe { &text.tail_claimed }
	return claimed.load() == 0 && claimed.compare_and_swap(0, 1)
}

// Consecutive short appends can grow geometrically while each
// JS string retains its own immutable prefix and exact visible length.
fn append_string_tail(left Utf16String, tail Utf16String) ?&PrimitiveString {
	length := left.len()
	if length > max_int / 3 - tail.len() { return none }
	count := length + tail.len()
	storage := left.storage_
	if storage != unsafe { nil } && storage.append_capacity != 0 {
		// Only the latest prefix can claim the tail. An append from an
		// older prefix forks through the ordinary exact-size concatenation.
		if storage.append_capacity >= count {
			if !stdatomic.compare_and_swap_u64(&storage.append_count, u64(length), u64(count)) { return none }
			copy_append_tail(left.units, length, tail)
			return &PrimitiveString{utf16: Utf16String{...left, count: count}}
		}
		if stdatomic.load_u64(&storage.append_count) != u64(length) { return none }
	}
	capacity := count + count / 2
	units := alloc_utf16_units(capacity)
	unsafe { vmemcpy(units, left.units, length * int(sizeof(u16))) }
	copy_append_tail(units, length, tail)
	grown := &Utf16Storage{append_capacity: capacity, append_count: u64(count)}
	return &PrimitiveString{utf16: Utf16String{storage_: grown, units: units, count: count}}
}

@[inline]
fn copy_append_tail(units &u16, offset int, tail Utf16String) {
	unsafe {
		if tail.len() == 1 {
			units[offset] = *tail.units
		} else {
			vmemmove(units + offset, tail.units, tail.len() * int(sizeof(u16)))
		}
	}
}
