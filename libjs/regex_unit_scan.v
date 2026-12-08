module libjs

// Select the matcher once, then specialize its scan over code units.
struct RegexWhitespaceUnit {}
struct RegexNonWhitespaceUnit {}
struct RegexDigitUnit {}
struct RegexNonDigitUnit {}
struct RegexWordUnit {}
struct RegexNonWordUnit {}

@[inline]
fn regex_unit_matches[P](matcher P,point u32) bool {
	$if P is RegexBytecodeCharClass { return regex_char_in_ranges(point,matcher.ranges) != matcher.negated }
	$else $if P is RegexLiteral { return point == matcher.code_point }
	$else $if P is RegexCharNoCase { return point == matcher.first || point == matcher.second }
	$else $if P is RegexAnyChar { return matcher.dot_all || !regex_is_line_terminator(point) }
	$else $if P is RegexWhitespaceUnit { return regex_is_whitespace(point) }
	$else $if P is RegexNonWhitespaceUnit { return !regex_is_whitespace(point) }
	$else $if P is RegexDigitUnit { return regex_is_digit(point) }
	$else $if P is RegexNonDigitUnit { return !regex_is_digit(point) }
	$else $if P is RegexWordUnit { return regex_is_word_char(point) }
	$else $if P is RegexNonWordUnit { return !regex_is_word_char(point) }
	$else { return false }
}

fn regex_greedy_code_units[P](input RegexInput,start uint,minimum u32,maximum ?u32,matcher P,mut output []i32) i32 {
	mut position := start
	mut count := i32(0)
	for position < input.len() {
		if !regex_unit_matches[P](matcher,u32(input.code_unit(position))) { position++; continue }
		match_start := position
		position++
		remaining := input.len()-match_start
		limit := match_start + if bound := maximum { if bound < remaining { uint(bound) } else { remaining } } else { remaining }
		for position < limit && regex_unit_matches[P](matcher,u32(input.code_unit(position))) { position++ }
		if position-match_start >= minimum {
			index := int(count)*2
			if index+1 >= output.len { return -1 }
			output[index] = i32(match_start)
			output[index+1] = i32(position)
			count++
		}
	}
	return count
}

fn regex_search_filtered_code_units[P](program &RegexProgram,input RegexInput,start uint,matcher P,mut output []i32,mut scratch RegexVmScratch) RegexVmResult {
	mut vm := regex_vm_state(program,input,start,mut scratch)
	mut hit_limit := false
	for position := start; position < input.len(); position++ {
		if !regex_unit_matches[P](matcher,u32(input.code_unit(position))) { continue }
		vm.reset(position)
		result := vm.run()
		if result == .match { regex_copy_captures_to_out(scratch.registers,program.capture_count,mut output); return result }
		if result == .limit_exceeded { hit_limit = true }
	}
	return if hit_limit { .limit_exceeded } else { .no_match }
}

fn regex_specialized_greedy_scan(input RegexInput,start uint,minimum u32,maximum ?u32,matcher RegexSimpleMatch,mut output []i32) ?i32 {
	match matcher {
		RegexBytecodeCharClass { return regex_greedy_code_units(input,start,minimum,maximum,matcher,mut output) }
		RegexLiteral { return regex_greedy_code_units(input,start,minimum,maximum,matcher,mut output) }
		RegexCharNoCase { return regex_greedy_code_units(input,start,minimum,maximum,matcher,mut output) }
		RegexAnyChar { return regex_greedy_code_units(input,start,minimum,maximum,matcher,mut output) }
		RegexBuiltinCharacterClass {
			match matcher {
				.whitespace { return regex_greedy_code_units(input,start,minimum,maximum,RegexWhitespaceUnit{},mut output) }
				.non_whitespace { return regex_greedy_code_units(input,start,minimum,maximum,RegexNonWhitespaceUnit{},mut output) }
				.digit { return regex_greedy_code_units(input,start,minimum,maximum,RegexDigitUnit{},mut output) }
				.non_digit { return regex_greedy_code_units(input,start,minimum,maximum,RegexNonDigitUnit{},mut output) }
				.word { return regex_greedy_code_units(input,start,minimum,maximum,RegexWordUnit{},mut output) }
				.non_word { return regex_greedy_code_units(input,start,minimum,maximum,RegexNonWordUnit{},mut output) }
			}
		}
		else { return none }
	}
}

fn regex_specialized_first_filter(program &RegexProgram,input RegexInput,start uint,matcher RegexSimpleMatch,mut output []i32,mut scratch RegexVmScratch) ?RegexVmResult {
	match matcher {
		RegexBytecodeCharClass { return regex_search_filtered_code_units(program,input,start,matcher,mut output,mut scratch) }
		RegexLiteral { return regex_search_filtered_code_units(program,input,start,matcher,mut output,mut scratch) }
		RegexCharNoCase { return regex_search_filtered_code_units(program,input,start,matcher,mut output,mut scratch) }
		RegexAnyChar { return regex_search_filtered_code_units(program,input,start,matcher,mut output,mut scratch) }
		RegexBuiltinCharacterClass {
			match matcher {
				.whitespace { return regex_search_filtered_code_units(program,input,start,RegexWhitespaceUnit{},mut output,mut scratch) }
				.non_whitespace { return regex_search_filtered_code_units(program,input,start,RegexNonWhitespaceUnit{},mut output,mut scratch) }
				.digit { return regex_search_filtered_code_units(program,input,start,RegexDigitUnit{},mut output,mut scratch) }
				.non_digit { return regex_search_filtered_code_units(program,input,start,RegexNonDigitUnit{},mut output,mut scratch) }
				.word { return regex_search_filtered_code_units(program,input,start,RegexWordUnit{},mut output,mut scratch) }
				.non_word { return regex_search_filtered_code_units(program,input,start,RegexNonWordUnit{},mut output,mut scratch) }
			}
		}
		else { return none }
	}
}
