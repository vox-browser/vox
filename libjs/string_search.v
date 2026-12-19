module libjs

import math
import os

const naive_string_search = os.getenv('VOX_LIBJS_NAIVE_STRING_SEARCH') != ''

// Runtime/StringPrototype.cpp::StringIndexOf and AK/Utf16View.h's code-unit
// substring search. The flattened V storage uses the same ordered comparisons.
pub fn string_index_of(text Utf16String, search Utf16String, from_index uint) ?uint {
	length := uint(text.len())
	search_length := uint(search.len())
	if search_length == 0 && from_index <= length { return from_index }
	if search_length > length || from_index > length - search_length { return none }
	if naive_string_search {
		for index in int(from_index) .. int(length - search_length) + 1 {
			if utf16_equals(text.as_slice()[index..index + search.len()], search.as_slice()) { return uint(index) }
		}
		return none
	}
	// Scan for the first code unit in blocks, then compare the remainder in
	// place at each candidate. The candidate order is unchanged.
	units := text.units
	needle := search.units
	first := unsafe { needle[0] }
	rest := search.len() - 1
	last := int(length - search_length)
	mut from := int(from_index)
	for {
		index := utf16_find_unit(units, from, last + 1, first)
		if index < 0 { break }
		if rest == 0 || unsafe { utf16_spans_equal(units + index + 1, needle + 1, rest) } {
			return uint(index)
		}
		from = index + 1
	}
	return none
}

pub fn string_last_index_of(text Utf16String, search Utf16String, from_index uint) ?uint {
	assert from_index <= uint(text.len()) && uint(search.len()) <= uint(text.len()) - from_index
	if naive_string_search || search.len() == 0 {
		for index := int(from_index); index >= 0; index-- {
			if utf16_equals(text.as_slice()[index..index + search.len()], search.as_slice()) { return uint(index) }
		}
		return none
	}
	units := text.units
	needle := search.units
	first := unsafe { needle[0] }
	rest := search.len() - 1
	for index := int(from_index); index >= 0; index-- {
		if unsafe { units[index] } == first
			&& (rest == 0 || unsafe { utf16_spans_equal(units + index + 1, needle + 1, rest) }) {
			return uint(index)
		}
	}
	return none
}

pub fn string_prototype_index_of(mut vm VM) !Value {
	text := string_primitive_from(mut vm)!
	search := vm.argument(0).to_primitive_string(mut vm)!
	mut start := uint(0)
	if vm.argument_count() > 1 {
		position := vm.argument(1).to_integer_or_infinity(mut vm)!
		start = uint(math.min(math.max(position, 0), text.length_in_utf16_code_units()))
	}
	if index := string_index_of(text.utf16, search.utf16, start) {
		return Value.from_f64(f64(index))
	}
	return Value.from_i32(-1)
}

pub fn string_prototype_last_index_of(mut vm VM) !Value {
	text := string_primitive_from(mut vm)!
	search := vm.argument(0).to_primitive_string(mut vm)!
	position := vm.argument(1).to_number(mut vm)!
	pos := if position.is_nan() { math.inf(1) } else { position.to_integer_or_infinity(mut vm)! }
	length := text.length_in_utf16_code_units()
	search_length := search.length_in_utf16_code_units()
	if length < search_length { return Value.from_i32(-1) }
	start := uint(math.min(math.max(pos, 0), length - search_length))
	if index := string_last_index_of(text.utf16, search.utf16, start) {
		return Value.from_f64(f64(index))
	}
	return Value.from_i32(-1)
}
