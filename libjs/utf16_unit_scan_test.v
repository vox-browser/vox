module libjs

@[direct_array_access]
fn utf16_unit_scan_test_pointer(units []u16) &u16 {
	return unsafe { &u16(units.data) }
}

// Every implementation must agree with the element-at-a-time reference, and a
// reported index must be the first matching unit in [start, end).
fn utf16_unit_scan_check(units []u16, start int, end int, needle u16) {
	data := utf16_unit_scan_test_pointer(units)
	expected := utf16_find_unit_naive(data, start, end, needle)
	assert utf16_find_unit_block(data, start, end, needle) == expected
	assert utf16_find_unit(data, start, end, needle) == expected
	$if amd64 {
		assert C.vox_utf16_find_unit(data, start, end, needle) == expected
	}
	if expected >= 0 {
		assert units[expected] == needle
		for index in start .. expected {
			assert units[index] != needle
		}
	}
}

fn utf16_unit_scan_starts(length int) []int {
	mut starts := [0, 1, 3, 7, 8, 9, 15, 16, 17, length / 2, length - 1, length, length + 5]
	mut unique := []int{}
	for start in starts {
		if start < 0 || start > length || start in unique { continue }
		unique << start
	}
	return unique
}

fn test_utf16_find_unit_matches_reference_over_ascii_and_wide_text() {
	texts := ['', 'a', 'aa', 'ab', 'ba', 'abcabc', 'banana', 'mississippi',
		'The quick brown Fox jumps over the lazy dog 0123456789', 'é', 'éé', 'école', 'Ünïcödé',
		'中文字符串', '😀', '😀😁😂', 'a😀b', '😀a', 'x中y字z',
		'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaab']
	fixed_needles := [u16(0), 1, 0x7f, 0x80, 0x4e2d, 0xd800, 0xdc00, 0xffff]
	for text in texts {
		units := utf16(text)
		mut needles := fixed_needles.clone()
		for unit in units {
			needles << unit
		}
		for needle in needles {
			for start in utf16_unit_scan_starts(units.len) {
				utf16_unit_scan_check(units, start, units.len, needle)
			}
		}
	}
}

fn test_utf16_find_unit_matches_reference_on_block_boundaries() {
	alphabet := [u16(`a`), u16(0x00e9), u16(0x4e2d), u16(0xd83d), u16(0xde00), u16(0xffff)]
	for length in [0, 1, 7, 8, 9, 15, 16, 17, 31, 32, 33, 63, 64, 65, 127, 128, 129, 1000] {
		for needle in alphabet {
			mut units := []u16{len: length, init: u16(`a`)}
			positions := [0, length - 1, length / 2]
			for position in positions {
				if position < 0 || position >= length { continue }
				units[position] = needle
				for start in [0, position, position + 1] {
					utf16_unit_scan_check(units, start, units.len, needle)
				}
				units[position] = u16(`a`)
			}
		}
	}
}

fn test_utf16_find_unit_matches_reference_on_pseudorandom_input() {
	alphabet := [u16(`a`), u16(`b`), u16(`c`), u16(0), u16(0x7f), u16(0x80), u16(0x00e9), u16(0x4e2d),
		u16(0xd83d), u16(0xde00), u16(0xffff)]
	mut seed := u32(0x9e3779b9)
	for _ in 0 .. 250 {
		seed = seed * 1664525 + 1013904223
		length := int(seed % 301)
		mut units := []u16{cap: length}
		for _ in 0 .. length {
			seed = seed * 1664525 + 1013904223
			units << alphabet[int(seed >> 16) % alphabet.len]
		}
		seed = seed * 1664525 + 1013904223
		needle := if length > 0 && (seed & 1) == 0 {
			units[int(seed >> 16) % length]
		} else {
			alphabet[int(seed >> 16) % alphabet.len]
		}
		seed = seed * 1664525 + 1013904223
		start := if length == 0 { 0 } else { int(seed >> 16) % (length + 1) }
		utf16_unit_scan_check(units, start, units.len, needle)
	}
}

fn test_utf16_find_unit_amd64_dispatch_reports_a_valid_level() {
	$if amd64 {
		assert C.vox_utf16_find_unit_avx2_available() in [0, 1]
	}
}

fn string_index_of_reference(text Utf16String, search Utf16String, from_index uint) ?uint {
	length := uint(text.len())
	search_length := uint(search.len())
	if search_length == 0 && from_index <= length { return from_index }
	if search_length > length || from_index > length - search_length { return none }
	for index in int(from_index) .. int(length - search_length) + 1 {
		if utf16_equals(text.as_slice()[index..index + search.len()], search.as_slice()) {
			return uint(index)
		}
	}
	return none
}

fn test_string_index_of_block_scan_matches_naive_reference() {
	haystacks := ['', 'a', 'aaaa', 'abababab', 'banana', 'The quick brown fox 中 😀 jumps',
		'ééééééééé', '😀😀😁😀', 'x' + 'y'.repeat(40) + 'z']
	needles := ['', 'a', 'ab', 'aa', 'b', 'ana', 'é', '😀', '中', 'missing', 'z', 'xyz']
	for haystack in haystacks {
		for needle in needles {
			for start in [uint(0), 1, 3, 8, uint(haystack.len)] {
				text := utf16_string(haystack)
				search := utf16_string(needle)
				assert string_index_of(text, search, start) == string_index_of_reference(text, search, start)
			}
		}
	}
}
