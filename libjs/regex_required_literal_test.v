// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn test_common_required_regex_literals_match_window_analysis() {
	// Cover zero code units, non-ASCII and isolated surrogate halves, along
	// with repeated units and both shorter-input orders.
	alphabet := [u16(0), `a`, `b`, 0x100, 0xd800, 0xdc00]
	mut seed := u32(1)
	for sample in 0 .. 120 {
		mut a := []u16{len: sample % 15}
		mut b := []u16{len: (sample * 7) % 22}
		for i in 0 .. a.len + b.len {
			seed = u32(u64(seed) * 1664525 + 1013904223)
			unit := alphabet[(seed >> 16) % u32(alphabet.len)]
			if i < a.len { a[i] = unit } else { b[i - a.len] = unit }
		}
		shorter, longer := if a.len <= b.len { a, b } else { b, a }
		assert regex_common_required(a, b) == regex_common_required_windows(shorter, longer)
		assert regex_common_required_prefixes(shorter, longer) == regex_common_required_windows(shorter, longer)
	}
}

fn test_common_required_regex_literal_limits_order_and_ownership() {
	a := []u16{len: 65, init: u16(index) + 1}
	mut b := a.clone()
	assert regex_common_required(a, b) == [a[..64].clone(), a[1..].clone()]

	// These runs only share single units. Keep the first sixteen in UTF-16
	// order even though the shorter input enumerates them in reverse.
	mut shorter := []u16{len: 18, init: u16(18 - index)}
	for unit in 1 .. 19 {
		b[2 * (unit - 1)] = u16(unit)
		b[2 * (unit - 1) + 1] = 255
	}
	selected := regex_common_required(shorter, b[..36])
	for i in 0 .. shorter.len { shorter[i] = 0 }
	assert selected.len == 16
	for i, literal in selected { assert literal == [u16(i + 1)] }
}
