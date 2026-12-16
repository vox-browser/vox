// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn test_short_utf16_word_comparisons_preserve_unaligned_span_boundaries() {
	values := [u16(0), 0xd800, 0x0041, 0x0100, 0xdc00, 0xffff, 0x20, 0x42, 0x1234,
		0x0000, 0xdbff, 0xdfff, 0x03b1, 0x0131, 0x0080, 0x00ff, 0x4321]
	for count in 0 .. values.len + 1 {
		byte_count := count * int(sizeof(u16))
		mut left := []u8{len: byte_count + 2, init: 0x55}
		mut right := []u8{len: byte_count + 2, init: 0xaa}
		unsafe {
			C.memcpy(&u8(left.data) + 1, values.data, uint(byte_count))
			C.memcpy(&u8(right.data) + 1, values.data, uint(byte_count))
		}
		a := unsafe { &u16(voidptr(&u8(left.data) + 1)) }
		b := unsafe { &u16(voidptr(&u8(right.data) + 1)) }
		assert utf16_spans_equal(a, b, count)
		for byte_index in 1 .. byte_count + 1 {
			right[byte_index] ^= 0x01
			assert !utf16_spans_equal(a, b, count)
			right[byte_index] ^= 0x01
		}
	}
}

fn test_fixed_ascii_spelling_comparison_preserves_exact_units_and_boundaries() {
	for spelling in ['', 'arguments', 'eval', 'await', 'async', 'yield', '#constructor', 'use strict', '\x00x'] {
		units := utf16(spelling)
		assert utf16_equals_ascii(units, spelling)
		assert !utf16_equals_ascii(units, spelling+'x')
		if units.len > 0 {
			mut changed := units.clone()
			changed[changed.len-1] = 0xd800
			assert !utf16_equals_ascii(changed, spelling)
		}
	}
	assert !utf16_equals_ascii([u16(0xc3), 0xa9], 'é')
	assert !utf16_equals_ascii(utf16('аrguments'), 'arguments') // Cyrillic first letter.
}

fn test_escaped_ascii_identifiers_still_mark_the_implicit_arguments_object() {
	parsed := parse_source('function f(a){return \\u0061rguments[0]}', .script)
	assert !parsed.has_errors()
	function := parsed.function_table.entries[0] or { panic('Missing function') }
	assert function.body.kind.scope()?.contains_access_to_arguments_object
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function f(a){return \\u0061rguments[0]};f(42)', vm.realm(), 'ascii-identifiers.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 42
}

fn test_escaped_eval_spelling_marks_the_implicit_arguments_object() {
	parsed := parse_source('function f() { return \\u0065val("1"); }', .script)
	assert !parsed.has_errors()
	function := parsed.function_table.entries[0] or { panic('Missing function') }
	assert function.parsing_insights.might_need_arguments_object
}
