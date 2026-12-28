// Copyright (c) 2026-present, the Ladybird developers.
// SPDX-License-Identifier: BSD-2-Clause
// LibRegex/Rust/src/regex.rs: compiled ownership and public execution paths.
module libjs

import platform

@[heap]
pub struct RegexEngine {
pub:
	program &RegexProgram @[required]
mut:
	flags        RegexAstFlags
	hints        RegexPatternHints
	literal_fast_path ?RegexLiteralFastPath
	suffix_starts ?&RegexSuffixStartPlan
	scratch      &RegexVmScratch @[required]
}

pub fn RegexEngine.compile(source []rune, flags RegexAstFlags) !&RegexEngine {
	// Lower the tree into caller-owned bytecode and hints, then discard the
	// syntax tree and all the parser's temporary arrays and maps together.
	syntax := platform.begin_thread_scratch('LibJS RegExp syntax tree')
	defer { syntax.finish() }
	parsed := parse_regex_ast_chars(source, flags) or {
		syntax.leave()
		return error(err.msg().clone())
	}
	syntax.leave()
	compiled := compile_regex_ast(parsed)
	mut program := &RegexProgram{ ...compiled }
	for index, instruction in program.instructions {
		program.instructions[index] = regex_resolve_instruction(instruction)
	}
	return &RegexEngine{
		program:      program
		flags:        flags
		hints:        regex_analyze_pattern(program, regex_compiler_body_zero_width(parsed.disjunction), regex_ast_required_hint(parsed, flags))
		literal_fast_path: regex_engine_literal_fast_path(parsed, flags)
		suffix_starts: regex_engine_suffix_start_plan(parsed, flags)
		scratch:      RegexVmScratch.new()
	}
}

fn regex_resolve_data(data RegexUnicodePropertyData) RegexUnicodePropertyData {
	return RegexUnicodePropertyData{
		...data
		resolved: if data.resolved != none {
			data.resolved
		} else {
			regex_resolve_property(data.name, data.value)
		}
	}
}

fn regex_resolve_simple(matcher RegexSimpleMatch) RegexSimpleMatch {
	return match matcher {
		RegexUnicodePropertyData { regex_resolve_data(matcher) }
		RegexSimpleUnion {
			RegexSimpleUnion{ left: box_regex_simple_match(regex_resolve_simple(*matcher.left)), right: box_regex_simple_match(regex_resolve_simple(*matcher.right)) }
		}
		else { matcher }
	}
}

fn regex_resolve_instruction(instruction RegexInstruction) RegexInstruction {
	return match instruction {
		RegexUnicodePropertyData { regex_resolve_data(instruction) }
		RegexStringPropertyMatch {
			RegexStringPropertyMatch{ ...instruction, property: regex_resolve_data(instruction.property) }
		}
		RegexGreedyLoop {
			RegexGreedyLoop{ ...instruction, matcher: regex_resolve_simple(instruction.matcher) }
		}
		RegexLazyLoop {
			RegexLazyLoop{ ...instruction, matcher: regex_resolve_simple(instruction.matcher) }
		}
		else { instruction }
	}
}

fn regex_engine_literal_terms(terms []RegexTerm, flags RegexAstFlags, ascii_only bool) ?[]u16 {
	mut units := []u16{}
	for term in terms {
		if term.quantifier != none { return none }
		atom := term.atom
		if atom !is RegexLiteral { return none }
		if (flags.unicode || flags.unicode_sets) && atom.code_point >= 0xd800 && atom.code_point <= 0xdfff {
			return none
		}
		if ascii_only && atom.code_point > 0x7f { return none }
		regex_append_code_point_wtf16(mut units, atom.code_point)?
	}
	return units
}

fn regex_engine_literal(pattern RegexPatternAst, flags RegexAstFlags) ?[]u16 {
	if flags.ignore_case && (flags.unicode || flags.unicode_sets) { return none }
	if pattern.disjunction.alternatives.len != 1 { return none }
	return regex_engine_literal_terms(pattern.disjunction.alternatives[0].terms, flags, false)
}

fn regex_engine_alternatives(pattern RegexPatternAst, flags RegexAstFlags) ?[][]u16 {
	if flags.ignore_case && (flags.unicode || flags.unicode_sets) { return none }
	if pattern.disjunction.alternatives.len < 2 || pattern.capture_count > 0 { return none }
	mut alternatives := [][]u16{}
	for alternative in pattern.disjunction.alternatives {
		literal := regex_engine_literal_terms(alternative.terms, flags, flags.ignore_case)?
		if literal.len == 0 { return none }
		alternatives << literal
	}
	return alternatives
}

fn regex_engine_word_literal(pattern RegexPatternAst, flags RegexAstFlags) ?[]u16 {
	if flags.unicode || flags.unicode_sets || pattern.capture_count > 0 || pattern.disjunction.alternatives.len != 1 {
		return none
	}
	terms := pattern.disjunction.alternatives[0].terms
	if terms.len < 3 || terms[0].quantifier != none || terms.last().quantifier != none {
		return none
	}
	first := terms[0].atom
	last := terms.last().atom
	if first !is RegexAssertionKind || first != .word_boundary { return none }
	if last !is RegexAssertionKind || last != .word_boundary { return none }
	literal := regex_engine_literal_terms(terms[1..terms.len - 1], flags, flags.ignore_case)?
	if literal.len == 0 || !regex_is_word_char(u32(literal[0])) || !regex_is_word_char(u32(literal.last())) {
		return none
	}
	return literal
}

pub fn (engine &RegexEngine) is_single_non_bmp_literal() bool {
	if !(engine.flags.unicode || engine.flags.unicode_sets) { return false }
	if path := engine.literal_fast_path {
		if path.kind != .literal { return false }
		literal := path.literals[0]
		return literal.len == 2 && is_utf16_high_surrogate(literal[0]) && is_utf16_low_surrogate(literal[1])
	}
	return false
}

fn (engine &RegexEngine) literal_at(input RegexInput, position uint, literal []u16) bool {
	if position > input.len() || uint(literal.len) > input.len() - position { return false }
	if !engine.flags.ignore_case { return input.matches_u16_at(position, literal) }
	if literal.all(it <= 0x7f) {
		return regex_matches_ascii_case_insensitive_u16_at(input, position, literal)
	}
	for index, unit in literal {
		if !regex_case_fold_eq(u32(input.code_unit(position + uint(index))), u32(unit), engine.flags.unicode || engine.flags.unicode_sets) {
			return false
		}
	}
	return true
}

fn regex_engine_word_boundaries(input RegexInput, start uint, end uint) bool {
	return (start == 0 || !regex_is_word_char(u32(input.code_unit(start - 1))))
		&& (end >= input.len() || !regex_is_word_char(u32(input.code_unit(end))))
}

fn regex_engine_write_pair(mut output []i32, start uint, end uint) {
	if output.len >= 2 {
		output[0] = i32(start)
		output[1] = i32(end)
	}
}

fn (engine &RegexEngine) literal_search(input RegexInput, start uint, literal []u16, words bool, mut output []i32) bool {
	if literal.len == 0 {
		regex_engine_write_pair(mut output, start, start)
		return true
	}
	if start > input.len() || uint(literal.len) > input.len() - start { return false }
	end := input.len() - uint(literal.len)
	for position := start; position <= end; position++ {
		if engine.literal_at(input, position, literal) && (!words || regex_engine_word_boundaries(input, position, position + uint(literal.len))) {
			regex_engine_write_pair(mut output, position, position + uint(literal.len))
			return true
		}
	}
	return false
}

fn (engine &RegexEngine) alternative_search(input RegexInput, start uint, alternatives [][]u16, mut output []i32) bool {
	if alternatives.len == 0 { return false }
	mut shortest := alternatives[0].len
	mut ascii_mask := [u64(0),u64(0)]!
	mut all_ascii := true
	mut shared_first := true
	first := alternatives[0][0]
	for literal in alternatives {
		shortest = if literal.len < shortest { literal.len } else { shortest }
		shared_first = shared_first && literal[0] == first
		unit := if engine.flags.ignore_case { regex_fold_ascii_for_compare(literal[0]) } else { literal[0] }
		if unit < 128 { ascii_mask[int(unit >> 6)] |= u64(1) << (unit & 63) } else { all_ascii = false }
	}
	if shortest == 0 || start > input.len() || uint(shortest) > input.len()-start { return false }
	shared_first = shared_first && engine.flags.ignore_case && first <= 127 && !regex_ascii_letter(first)
	checked_places := if engine.flags.ignore_case { if shortest-1 < 3 { shortest-1 } else { 3 } } else { 0 }
	mut places := [3][2]u64{}
	mut check_places := checked_places > 0
	for literal in alternatives {
		for index in 0..checked_places {
			unit := regex_fold_ascii_for_compare(literal[index+1])
			if unit < 128 { places[index][int(unit >> 6)] |= u64(1) << (unit & 63) } else { check_places = false }
		}
	}
	end := input.len()-uint(shortest)+1
	mut position := start
	for position < end {
		if shared_first { position = input.find_code_unit(position,end,first) or { return false } }
		actual := input.code_unit(position)
		folded := if engine.flags.ignore_case { regex_fold_ascii_for_compare(actual) } else { actual }
		if all_ascii && (folded >= 128 || (ascii_mask[int(folded >> 6)] & (u64(1) << (folded & 63))) == 0) { position++; continue }
		mut differs := false
		if check_places {
			for index in 0..checked_places {
				unit := regex_fold_ascii_for_compare(input.code_unit(position+uint(index)+1))
				if unit >= 128 || (places[index][int(unit >> 6)] & (u64(1) << (unit & 63))) == 0 { differs = true; break }
			}
		}
		if !differs {
			for literal in alternatives {
				candidate := if engine.flags.ignore_case { regex_fold_ascii_for_compare(literal[0]) } else { literal[0] }
				if candidate == folded && engine.literal_at(input,position,literal) {
					regex_engine_write_pair(mut output,position,position+uint(literal.len))
					return true
				}
			}
		}
		position++
	}
	return false
}

pub fn (mut engine RegexEngine) exec(input RegexInput, start uint, mut output []i32) RegexVmResult {
	return engine.exec_with_scratch(input, start, mut output, mut engine.scratch)
}

// The engine's program and search plans are immutable during a match. JS
// callers supply their VM's workspace because matching never calls author code.
fn (engine &RegexEngine) exec_with_scratch(input RegexInput, start uint, mut output []i32, mut scratch RegexVmScratch) RegexVmResult {
	if engine.flags.sticky {
		return regex_execute_anchored_into_with_scratch(engine.program, input, start, engine.hints, mut output, mut scratch)
	}
	if path := engine.literal_fast_path {
		return if engine.literal_fast_search(input,start,path,mut output) { .match } else { .no_match }
	}
	mut search_start := start
	if plan := engine.suffix_starts {
		search_start = engine.suffix_start_candidate(input, start, plan) or {
			$if test { if regex_suffix_starts_diagnostics { regex_suffix_rejections++ } }
			return .no_match
		}
		$if test {
			if regex_suffix_starts_diagnostics && search_start > start {
				regex_suffix_searches++
				regex_suffix_skipped_positions += u64(search_start - start)
			}
		}
		// The reverse scan consumed a complete sequence of optional
		// literals. All remaining terms can match empty, the end anchor
		// fixes the other boundary and there are no subcaptures.
		if direct_optional_suffix && plan.optional_tail.len > 0 {
			if output.len > 0 { output[0] = i32(search_start) }
			if output.len > 1 { output[1] = i32(input.len()) }
			return .match
		}
	}
	return regex_execute_into_with_scratch(engine.program, input, search_start, engine.hints, mut output, mut scratch)
}

pub fn (mut engine RegexEngine) test(input RegexInput, start uint) RegexVmResult {
	mut pair := [i32(-1), -1]
	return engine.exec(input, start, mut pair)
}

pub fn (mut engine RegexEngine) find_all(input RegexInput,start uint,mut output []i32) i32 {
	mut sink := RegexFixedMatchBuffer{data:unsafe { &i32(output.data) },capacity:output.len}
	return engine.find_all_to_sink(input,start,mut sink,mut engine.scratch)
}

pub fn (mut engine RegexEngine) find_all_pairs(input RegexInput,start uint) ?[]RegexMatchPair {
	return engine.find_all_pairs_with_scratch(input,start,mut engine.scratch)
}

fn (engine &RegexEngine) find_all_pairs_with_scratch(input RegexInput,start uint,mut scratch RegexVmScratch) ?[]RegexMatchPair {
	mut sink := RegexGrowingMatchBuffer{}
	if engine.find_all_to_sink(input,start,mut sink,mut scratch) < 0 { unsafe { sink.matches.free() }; return none }
	return sink.matches
}

fn (engine &RegexEngine) find_all_to_sink(input RegexInput,start uint,mut sink RegexMatchSink,mut scratch RegexVmScratch) i32 {
	path := engine.literal_fast_path or { return regex_find_all_with_sink(engine.program,input,start,engine.hints,mut sink,mut scratch) }
	mut position := start
	mut count := i32(0)
	for position <= input.len() {
		mut slots := [i32(-1),-1]
		if !engine.literal_fast_search(input,position,path,mut slots) { break }
		pair := regex_capture_pair(slots,0) or { break }
		if !sink.push(pair) { return -1 }
		count++
		position = if pair.end == pair.start { pair.end+1 } else { pair.end }
	}
	return count
}
