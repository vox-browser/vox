module html

import os

const retain_named_character_reference_prefix_lookup = os.getenv('VOX_RETAIN_NAMED_CHARACTER_REFERENCE_PREFIX_LOOKUP') == '1'

// The tokenizer has consumed the ampersand. A complete semicolon-terminated
// name can be committed immediately, including when it decodes to the quote
// delimiting this attribute. Legacy spellings and incomplete references use
// the ordinary matcher and its attribute-specific ambiguity rules.
fn (mut t HTMLTokenizer) consume_common_quoted_reference(stop StopAtInsertionPoint) bool {
	if !t.input_stream_closed { return false }
	mut limit := t.decoded_input.len
	if stop == .yes {
		if insertion_point := t.insertion_point {
			if insertion_point < limit { limit = insertion_point }
		}
	}
	available := limit - t.current_offset
	if available < 3 { return false }
	input := unsafe { &rune(t.decoded_input.data) + t.current_offset }
	value, length := common_quoted_reference(input, available)
	if length == 0 { return false }
	t.current_builder << value
	t.skip(length)
	return true
}

fn common_quoted_reference(input &rune, available int) (rune, int) {
	unsafe {
		match input[0] {
			`q` {
				if available >= 5 && input[1] == `u` && input[2] == `o` && input[3] == `t` && input[4] == `;` { return `"`, 5 }
			}
			`a` {
				if available >= 4 && input[1] == `m` && input[2] == `p` && input[3] == `;` { return `&`, 4 }
				if available >= 5 && input[1] == `p` && input[2] == `o` && input[3] == `s` && input[4] == `;` { return `'`, 5 }
			}
			`l` { if input[1] == `t` && input[2] == `;` { return `<`, 3 } }
			`g` { if input[1] == `t` && input[2] == `;` { return `>`, 3 } }
			`n` {
				if available >= 5 && input[1] == `b` && input[2] == `s` && input[3] == `p` && input[4] == `;` { return rune(0xa0), 5 }
			}
			else {}
		}
	}
	return 0, 0
}

// Named character reference matching for the HTML tokenizer.
//
// Ladybird (C++) uses a generated DAFSA (deterministic acyclic finite state automaton) to match
// named character references one code point at a time while tracking the longest complete match
// and how many code points were "overconsumed" past it (so the tokenizer can backtrack, e.g.
// `&notit` backtracks to `&not`). The generated, sorted fixed table stores
// each name and its one or two code points without runtime maps or vectors.

fn named_char_ref_lower_bound(name string) int {
	mut first := 0
	mut end := named_char_ref_data.len
	for first < end {
		middle := first + (end - first) / 2
		if named_char_ref_data[middle].name < name {
			first = middle + 1
		} else {
			end = middle
		}
	}
	return first
}

$if test {
	fn named_char_ref_has_prefix(prefix string) bool {
		index := named_char_ref_lower_bound(prefix)
		return index < named_char_ref_data.len && named_char_ref_data[index].name.starts_with(prefix)
	}
}

struct NamedCharacterReferenceMatcher {
mut:
	// A half-open range in the sorted table. Every name in it shares the
	// consumed prefix, so its next byte is ordered within this range.
	first          int
	limit          int = named_char_ref_data.len
	consumed_count int
	last_match_index int = -1
	// Only the retained prefix lookup keeps an allocated copy of the prefix.
	prefix_lookup_text string
}

fn (mut m NamedCharacterReferenceMatcher) reset() {
	m.first = 0
	m.limit = named_char_ref_data.len
	m.consumed_count = 0
	m.last_match_index = -1
	m.prefix_lookup_text = ''
}

// If `c` is the code point of a child of the current node, advances and returns true.
fn (mut m NamedCharacterReferenceMatcher) try_consume_code_point(c rune) bool {
	if u32(c) > 0x7f {
		return false
	}
	return m.try_consume_ascii_char(u8(c))
}

fn (mut m NamedCharacterReferenceMatcher) try_consume_ascii_char(c u8) bool {
	if c == 0 || c > 0x7f { return false }
	if retain_named_character_reference_prefix_lookup {
		return m.try_consume_using_prefix_lookup(c)
	}
	depth := m.consumed_count
	first := named_char_ref_byte_lower_bound(m.first, m.limit, depth, c)
	if first == m.limit { return false }
	name := named_char_ref_data[first].name
	if name.len <= depth || name[depth] != c { return false }
	m.first = first
	m.limit = named_char_ref_byte_lower_bound(first + 1, m.limit, depth, c + 1)
	m.consumed_count++
	// A complete name sorts ahead of its longer continuations.
	if name.len == m.consumed_count { m.last_match_index = first }
	return true
}

fn named_char_ref_byte_lower_bound(start int, limit int, depth int, byte u8) int {
	mut first := start
	mut end := limit
	for first < end {
		middle := first + (end - first) / 2
		name := named_char_ref_data[middle].name
		if name.len <= depth || name[depth] < byte {
			first = middle + 1
		} else {
			end = middle
		}
	}
	return first
}

fn (mut m NamedCharacterReferenceMatcher) try_consume_using_prefix_lookup(c u8) bool {
	candidate := m.prefix_lookup_text + c.ascii_str()
	index := named_char_ref_lower_bound(candidate)
	if index == named_char_ref_data.len || !named_char_ref_data[index].name.starts_with(candidate) {
		return false
	}
	m.prefix_lookup_text = candidate
	m.consumed_count = candidate.len
	if named_char_ref_data[index].name == candidate {
		m.last_match_index = index
	}
	return true
}

// The code points associated with the last (longest) complete match, if any.
fn (m NamedCharacterReferenceMatcher) code_points() ?NamedCharacterReferenceData {
	if m.last_match_index < 0 || m.last_match_index >= named_char_ref_data.len {
		return none
	}
	return named_char_ref_data[m.last_match_index]
}

fn (m &NamedCharacterReferenceMatcher) last_match_ends_with_semicolon() bool {
	return m.last_match_index >= 0 && named_char_ref_data[m.last_match_index].name.ends_with(';')
}

// How many code points were consumed past the end of the longest complete match.
fn (m &NamedCharacterReferenceMatcher) overconsumed_code_points() int {
	if m.last_match_index < 0 { return m.consumed_count }
	return m.consumed_count - named_char_ref_data[m.last_match_index].name.len
}

// The XML adapter resolves complete named HTML references through the same
// generated table as the HTML tokenizer, without exposing its incremental
// matcher.
pub fn resolve_named_character_reference(name string) ?string {
	key := if name.ends_with(';') { name } else { name + ';' }
	index := named_char_ref_lower_bound(key)
	if index == named_char_ref_data.len || named_char_ref_data[index].name != key {
		return none
	}
	code_points := named_char_ref_data[index]
	mut value := []rune{cap: 2}
	value << rune(code_points.first)
	if code_points.second != 0 {
		value << rune(code_points.second)
	}
	return value.string()
}
