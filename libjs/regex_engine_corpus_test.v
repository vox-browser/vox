module libjs

import encoding.hex

fn regex_engine_fixture_flags(mask int) RegexAstFlags {
	return RegexAstFlags{
		global:       mask & 1 != 0
		ignore_case:  mask & 2 != 0
		multiline:    mask & 4 != 0
		dot_all:      mask & 8 != 0
		unicode:      mask & 16 != 0
		unicode_sets: mask & 32 != 0
		sticky:       mask & 64 != 0
		has_indices:  mask & 128 != 0
	}
}

fn test_v_regex_engine_matches_pinned_rust_results_and_all_capture_slots() {
	mut count := 0
	for row in $embed_file('testdata/regex-engine.tsv').to_string().split_into_lines() {
		if row.len == 0 || row.starts_with('#') { continue }
		fields := row.split('\t')
		assert fields.len == 7, row
		pattern := hex.decode(fields[2])!.bytestr()
		mut actual := ''
		if mut engine := RegexEngine.compile(pattern.runes(), regex_engine_fixture_flags(fields[1].int())) {
			mut units := []u16{}
			for offset := 0; offset < fields[3].len; offset += 4 {
				units << u16(fields[3][offset..offset + 4].parse_uint(16, 16)!)
			}
			input := if fields[0] in ['a', 'b'] {
				RegexInput(RegexAsciiInput{ bytes: units.map(u8(it)) })
			} else {
				RegexInput(RegexUtf16Input{ units: units })
			}
			mut output := []i32{len: fields[5].int(), init: -77}
			start := uint(fields[4].u64())
			mut result := 0
			if fields[0] in ['f', 'b'] {
				result = int(engine.find_all(input, start, mut output))
			} else {
				status := if fields[0] == 't' {
					engine.test(input, start)
				} else {
					engine.exec(input, start, mut output)
				}
				result = match status {
					.match { 1 }
					.no_match { 0 }
					.limit_exceeded { -1 }
				}
			}
			actual = '${result};${output.map(it.str()).join(',')};${engine.program.capture_count};${if engine.is_single_non_bmp_literal() {
				1
			} else {
				0
			}}'
		} else {
			actual = '!${err.msg()}'
		}
		assert actual == fields[6], 'op=${fields[0]} flags=${fields[1]} pattern=${pattern} input=${fields[3]} start=${fields[4]} cap=${fields[5]}'
		count++
	}
	assert count == 26544
}

fn test_sticky_unit_checks_only_the_requested_position_and_copies_available_slots() {
	for pattern in [r'\s', '[^a-z]', ' '] {
		mut engine := RegexEngine.compile(pattern.runes(), RegexAstFlags{sticky: true})!
		assert engine.hints.simple_scan != none
		for input in [RegexInput(RegexAsciiInput{bytes: 'x '.bytes()}),
			RegexInput(RegexUtf16Input{units: [u16(120), 32]})] {
			for size in 0 .. 4 {
				mut output := []i32{len: size, init: -77}
				for start in [uint(0), 2, 3] {
					assert engine.exec(input, start, mut output) == .no_match
					for slot in output { assert slot == -77 }
				}
				assert engine.exec(input, 1, mut output) == .match
				if size > 0 { assert output[0] == 1 }
				if size > 1 { assert output[1] == 2 }
				if size > 2 { assert output[2] == -77 }
			}
		}
		assert (engine.scratch.registers.len == 0) == direct_sticky_unit
	}
}

fn test_sticky_unit_keeps_quantifiers_captures_and_unicode_on_vm() {
	mut output := [i32(-1), -1, -1, -1]
	mut repeated := RegexEngine.compile(r'\s+'.runes(), RegexAstFlags{sticky: true})!
	assert repeated.exec(RegexAsciiInput{bytes: '  x'.bytes()}, 0, mut output) == .match
	assert output == [i32(0), 2, -1, -1]
	mut captured := RegexEngine.compile(r'(\d)'.runes(), RegexAstFlags{sticky: true})!
	assert captured.exec(RegexAsciiInput{bytes: 'a1'.bytes()}, 1, mut output) == .match
	assert output == [i32(1), 2, 1, 2]
	mut unicode := RegexEngine.compile(r'\S'.runes(), RegexAstFlags{sticky: true, unicode: true})!
	input := RegexUtf16Input{units: [u16(0xd83d), 0xde00]}
	assert unicode.exec(input, 0, mut output) == .match
	assert output == [i32(0), 2, 1, 2]
	assert unicode.exec(input, 1, mut output) == .no_match
}
