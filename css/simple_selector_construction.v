module css

import os

const retain_class_selector_builder = os.getenv('VOX_RETAIN_CLASS_SELECTOR_BUILDER') == '1'
const trace_class_selector_builder = os.getenv('VOX_TRACE_CLASS_SELECTOR_BUILDER') == '1'
const disable_selector_chains = os.getenv('VOX_DISABLE_SELECTOR_CHAINS') != ''
const disable_simple_selector_construction = os.getenv('VOX_DISABLE_SIMPLE_SELECTOR_CONSTRUCTION') != ''
const repeat_selector_name_copy = os.getenv('VOX_REPEAT_SELECTOR_NAME_COPY') == '1'
const trace_selector_name_copies = os.getenv('VOX_TRACE_SELECTOR_NAME_COPIES') == '1'

fn selector_ascii_name_start(byte u8) bool {
	return (byte >= `a` && byte <= `z`) || (byte >= `A` && byte <= `Z`) || byte in [u8(`-`), `_`]
}

fn selector_ascii_name_continue(byte u8) bool {
	return selector_ascii_name_start(byte) || (byte >= `0` && byte <= `9`)
}

// Plain ASCII name selectors need no escaping, nested selector graphs or recovery
// builders. Construct their final owned graph directly; every other spelling
// keeps the complete parser and its scratch/publication boundary.
fn simple_owned_selector(input string) ?Selector {
	text := input.trim_space()
	if disable_simple_selector_construction || text.len == 0 { return none }
	mut starts := [16]int{}
	mut ends := [16]int{}
	mut kinds := [16]SimpleSelectorType{}
	mut boundaries := [16]int{}
	mut combinators := [16]Combinator{}
	mut group := 0
	mut count := 0
	mut i := 0
	for i < text.len {
		if count == 16 { return none }
		if count > 0 && (text[i] == `>` || is_ascii_whitespace_byte(text[i])) {
			if disable_selector_chains { return none }
			boundaries[group] = count
			group++
			for i < text.len && is_ascii_whitespace_byte(text[i]) { i++ }
			combinators[group] = .descendant
			if i < text.len && text[i] == `>` {
				combinators[group] = .immediate_child
				i++
				for i < text.len && is_ascii_whitespace_byte(text[i]) { i++ }
			}
			if i == text.len { return none }
		}
		mut kind := SimpleSelectorType.tag_name
		if text[i] == `.` { kind = .class; i++ }
		else if text[i] == `#` { kind = .id; i++ }
		else if count != 0 && (group == 0 || boundaries[group - 1] != count) { return none }
		if i >= text.len || !selector_ascii_name_start(text[i]) { return none }
		if text[i] == `-` && (i + 1 >= text.len || !selector_ascii_name_start(text[i + 1])) { return none }
		starts[count] = i
		kinds[count] = kind
		i++
		for i < text.len && selector_ascii_name_continue(text[i]) { i++ }
		// A single validated class has exactly one compound and one name.
		// Own both strings before the caller reuses its prelude buffer.
		if count == 0 && kind == .class && i == text.len && !retain_class_selector_builder
			&& !repeat_selector_name_copy && !trace_selector_name_copies {
			if trace_class_selector_builder { eprintln('Vox selector: single class') }
			name := SelectorName.new(text[1..])
			return Selector{data_: &SelectorData{
				text: input.clone()
				compound_selectors: [CompoundSelector{
					simple_selectors: [SimpleSelector.with_name(.class, name)]
				}]
				can_use_fast_matches: true
				specificity: 1 << 8
			}}
		}
		ends[count] = i
		count++
	}
	// With at most 16 components, no specificity byte can overflow.
	mut specificity := u32(0)
	boundaries[group] = count
	mut compounds := []CompoundSelector{cap: group + 1}
	mut start := 0
	for g in 0 .. group + 1 {
		mut simple := []SimpleSelector{cap: boundaries[g] - start}
		for index in start .. boundaries[g] {
			// A string slice owns its bytes, including a full-span tag name.
			// The selector input itself may be a temporary serialization buffer.
			spelling := text[starts[index]..ends[index]]
			name := SelectorName.new(if repeat_selector_name_copy { spelling.clone() } else { spelling })
			if trace_selector_name_copies && !repeat_selector_name_copy {
				eprintln('Vox selector: reused owned name')
			}
			if kinds[index] == .tag_name {
				specificity++
				simple << SimpleSelector.with_qualified_name(.tag_name, SelectorQualifiedName{name:name})
			} else {
				specificity += if kinds[index] == .id { u32(1 << 16) } else { u32(1 << 8) }
				simple << SimpleSelector.with_name(kinds[index], name)
			}
		}
		compounds << CompoundSelector{combinator: combinators[g], simple_selectors: simple}
		start = boundaries[g]
	}
	mut data := &SelectorData{
		text: input.clone()
		compound_selectors: compounds
		can_use_fast_matches: true
		specificity: specificity
	}
	selector := Selector{data_: data}
	if group > 0 {
		data.ancestor_hashes, data.can_use_ancestor_filter = selector_ancestor_hashes(selector)
	}
	return selector
}
