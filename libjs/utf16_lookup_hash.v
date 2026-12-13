// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const utf16_lookup_array_walk = os.getenv('VOX_LIBJS_UTF16_LOOKUP_ARRAY_WALK') == '1'
const utf16_lookup_hash_offset = u64(14695981039346656037)

@[inline]
fn utf16_fnv1a(units &u16, count int) u64 {
	mut hash := utf16_lookup_hash_offset
	for index in 0 .. count {
		hash = (hash ^ u64(unsafe { units[index] })) * 1099511628211
	}
	return hash
}

// The string already owns a bounded span. Hash the same UTF-16 code units as
// the array loop, including unpaired surrogates and embedded zeroes.
fn utf16_lookup_hash(text Utf16String) u64 {
	if utf16_lookup_array_walk {
		return utf16_lookup_array_hash(&text)
	}
	return utf16_fnv1a(text.units, text.count)
}

// Keep the slice conversion and checked array iteration in the diagnostic
// path so a raw-span lookup can remain a leaf function.
@[noinline]
fn utf16_lookup_array_hash(text &Utf16String) u64 {
	return utf16_fnv1a_array(text.as_slice())
}

@[noinline]
fn utf16_fnv1a_array(units []u16) u64 {
	mut hash := utf16_lookup_hash_offset
	for unit in units { hash = (hash ^ u64(unit)) * 1099511628211 }
	return hash
}
