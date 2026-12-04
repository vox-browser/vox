// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os

const utf16_lookup_array_walk = os.getenv('VOX_LIBJS_UTF16_LOOKUP_ARRAY_WALK') == '1'
const utf16_lookup_hash_offset = u64(14695981039346656037)

// The string already owns a bounded span. Hash the same UTF-16 code units as
// the array loop, including unpaired surrogates and embedded zeroes.
fn utf16_lookup_hash(text Utf16String) u64 {
	mut hash := utf16_lookup_hash_offset
	if utf16_lookup_array_walk {
		for unit in text.as_slice() { hash = (hash ^ u64(unit)) * 1099511628211 }
		return hash
	}
	units := text.units
	for index in 0 .. text.count {
		hash = (hash ^ u64(unsafe { units[index] })) * 1099511628211
	}
	return hash
}
