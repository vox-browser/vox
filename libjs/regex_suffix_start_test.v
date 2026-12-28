module libjs

fn test_required_literal_hints_outlive_the_analysis_workspace() {
	pattern := parse_regex_ast(r'(?:abcd|xbcd)z', RegexAstFlags{})!
	hint := regex_ast_required_hint(pattern, RegexAstFlags{}) or { panic('missing required literal') }
	assert hint.literal == utf16('bcd')
	suffix_pattern := parse_regex_ast(r'(?:abcd|xbcd)*x$', RegexAstFlags{})!
	guard := regex_required_suffix_guard(suffix_pattern.disjunction.alternatives[0].terms[0].atom) or {
		panic('missing suffix guard')
	}
	assert guard.literal == utf16('bcd')
}

fn test_suffix_prefix_width_overflow_stays_a_safe_upper_bound() {
	assert regex_width_add(u64(0xffffffff), 2) == u64(0x100000001)
	assert regex_width_multiply(u64(0xffffffff), 2) == u64(0x1fffffffe)
	assert regex_width_add(regex_width_limit - 1, 2) == regex_width_limit
	assert regex_width_multiply(regex_width_limit, 2) == regex_width_limit
}

fn test_suffix_start_hints_preserve_matches_captures_and_search_offsets() {
	defer { set_regex_suffix_starts_for_testing(true) }
	for pattern in [
		r'^[\x20\t\r\n\f]+|((?:^|[^\\])(?:\\.)*)[\x20\t\r\n\f]+$',
		r'(a|bc)x+$',
		r'(a?b{0,3})x{1,2}$',
		r'(a|b?c?)x+$',
		r'(?:a|bc){0,2}x+$',
		r'(?:a\\.)*x+$',
		r'(a*)x+$',
		r'(?=(a?))a?x+$',
		r'(?<=(a))x+$',
		r'^a|x+$',
		r'^(?:)|x+$',
		r'^(?:😀)|x+$',
		r'(a)\1x+$',
		r'a?x+$',
	] {
		set_regex_suffix_starts_for_testing(false)
		mut control := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		set_regex_suffix_starts_for_testing(true)
		mut candidate := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		for text in ['', 'x', 'xxxx', 'axxx', 'abxx', 'bcxxx', 'aaaaax', 'a\\x', 'a\\.x', '.arrow ',
			' ', '\t ', 'a\n', '😀xx', '😀', 'zzzzx'] {
			input := RegexUtf16Input{ units: utf16_string(text).as_slice() }
			for start in 0 .. input.units.len + 2 {
				mut expected := []i32{len: int(control.program.capture_count + 1) * 2, init: -1}
				mut actual := expected.clone()
				status := control.exec(input, uint(start), mut expected)
				assert candidate.exec(input, uint(start), mut actual) == status, '${pattern}: ${text}: ${start}'
				assert actual == expected, '${pattern}: ${text}: ${start}'
			}
		}
	}
}

fn test_suffix_start_hints_skip_only_impossible_positions_and_retain_fallbacks() {
	defer { diagnose_regex_suffix_starts_for_testing(false) }
	mut engine := RegexEngine.compile(r'^[\x20\t\r\n\f]+|((?:^|[^\\])(?:\\.)*)[\x20\t\r\n\f]+$'.runes(), RegexAstFlags{})!
	assert engine.suffix_starts != none
	diagnose_regex_suffix_starts_for_testing(true)
	mut captures := []i32{len: 4, init: -1}
	assert engine.exec(RegexUtf16Input{ units: utf16_string('.ajax-yn-button .togglebutton ').as_slice() }, 0, mut captures) == .match
	assert captures == [28, 30, 28, 29]
	activity := diagnose_regex_suffix_starts_for_testing(false)
	assert activity.searches > 0 && activity.skipped_positions > 0
	for flags in [RegexAstFlags{ ignore_case: true }, RegexAstFlags{ multiline: true },
		RegexAstFlags{ unicode: true }, RegexAstFlags{ unicode_sets: true },
		RegexAstFlags{ sticky: true }] {
		fallback := RegexEngine.compile(r'a?x+$'.runes(), flags)!
		assert fallback.suffix_starts == none
	}
}

fn test_optional_literal_tail_skips_only_impossible_starts() {
	defer {
		set_regex_suffix_starts_for_testing(true)
		diagnose_regex_suffix_starts_for_testing(false)
	}
	for pattern in [r'\/*\*?$', r'a*$', r'a{0,2}b?$', r'a??a{0,2}?$', r'a*b?a*$',
		r'a{0}b*$', r'\u00e9*\x21?$', r'\uDE00?$'] {
		set_regex_suffix_starts_for_testing(false)
		mut control := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		set_regex_suffix_starts_for_testing(true)
		mut engine := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		assert (engine.suffix_starts != none) == optional_literal_suffix
		for text in ['', 'path///*', 'path//', 'path*', 'xaaaa', 'aaaab', 'abaaa', 'a\n', 'éé!', '😀'] {
			input := RegexUtf16Input{units: utf16_string(text).as_slice()}
			for start in 0 .. input.units.len + 2 {
				mut expected := [i32(-1), -1, 17]
				mut actual := expected.clone()
				status := control.exec(input, uint(start), mut expected)
				assert engine.exec(input, uint(start), mut actual) == status
				assert actual == expected, '${pattern} on ${text} from ${start}'
			}
		}
	}

	mut route := RegexEngine.compile(r'\/*\*?$'.runes(), RegexAstFlags{})!
	diagnose_regex_suffix_starts_for_testing(true)
	mut pair := [i32(-1), -1]
	assert route.exec(RegexAsciiInput{bytes: 'path///*'.bytes()}, 1, mut pair) == .match
	assert pair == [i32(4), 8]
	activity := diagnose_regex_suffix_starts_for_testing(false)
	assert activity.skipped_positions == if optional_literal_suffix { u64(3) } else { u64(0) }
}

fn test_optional_literal_tail_rejects_mandatory_terms_and_alternatives() {
	for pattern in [r'a+b?$', r'(a*)b?$', r'a*|b?$', r'a*b?', r'[ab]*$'] {
		engine := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		assert engine.suffix_starts == none
	}
}

fn test_optional_suffix_exact_span_with_short_outputs_and_overlapping_runs() {
	defer { set_regex_suffix_starts_for_testing(true) }
	for pattern in [r'a{0,2}?b?a*?$', r'a*b{0}a?$', r'a?b?a?b?$', r'\/*\*?$'] {
		set_regex_suffix_starts_for_testing(false)
		mut control := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		set_regex_suffix_starts_for_testing(true)
		mut engine := RegexEngine.compile(pattern.runes(), RegexAstFlags{})!
		for text in ['', 'aaabaa', 'baaba', 'aaa', 'abab', '/path///*', 'x\n'] {
			input := RegexAsciiInput{bytes: text.bytes()}
			for start in 0 .. text.len + 2 {
				for size in 0 .. 4 {
					mut expected := []i32{len: size, init: -9}
					mut actual := expected.clone()
					status := control.exec(input, uint(start), mut expected)
					assert engine.exec(input, uint(start), mut actual) == status
					assert actual == expected, '${pattern} on ${text} from ${start}'
				}
			}
		}
		if optional_literal_suffix && direct_optional_suffix {
			assert engine.scratch.registers.len == 0
		}
	}
}
