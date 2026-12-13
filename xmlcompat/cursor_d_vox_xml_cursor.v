// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

module xmlcompat

import encoding.xml as vxml

// This file requires the XML string cursor API from V PR #32998.
fn xml_parse_prepared(source string) !(vxml.XMLDocument, int) {
	return vxml.XMLDocument.from_string_with_consumed(source, preserve_text: true)
}

@[heap]
struct XMLLiteralParseState {
mut:
	special_nodes []SpecialNode
}

fn (mut state XMLLiteralParseState) inline_markup(source string, start int) !vxml.XMLInlineMarkupResult {
	if xml_has_prefix(source, start, '<!--') {
		end := source.index_after('-->', start + 4) or { return error('unterminated XML comment') }
		data := source.substr_unsafe(start + 4, end)
		if data.contains('--') || data.ends_with('-') { return error('invalid XML comment') }
		if !data.starts_with('!') {
			return vxml.XMLInlineMarkupResult{ node: vxml.XMLComment{data.clone()}, end: end + 3 }
		}
		index := state.special_nodes.len
		state.special_nodes << SpecialNode{ is_comment: true, data: data.clone() }
		return vxml.XMLInlineMarkupResult{ node: vxml.XMLComment{'!${index}'}, end: end + 3 }
	}
	if xml_has_prefix(source, start, '<![CDATA[') {
		end := source.index_after(']]>', start + 9) or { return error('unterminated CDATA') }
		return vxml.XMLInlineMarkupResult{ node: vxml.XMLCData{source[start + 9..end]}, end: end + 3 }
	}
	if xml_has_prefix(source, start, '<?') {
		end := source.index_after('?>', start + 2) or { return error('unterminated XML processing instruction') }
		mut target_end := start + 2
		for target_end < end && !xml_is_space(source[target_end]) { target_end++ }
		target := source[start + 2..target_end]
		check_name(target)!
		if target.len == 3 && target.to_lower() == 'xml' {
			return error('XML declaration is only permitted at the beginning of the document')
		}
		index := state.special_nodes.len
		state.special_nodes << SpecialNode{ target: target, data: source[target_end..end].trim_space() }
		return vxml.XMLInlineMarkupResult{ node: vxml.XMLComment{'!${index}'}, end: end + 2 }
	}
	return error('unsupported inline XML declaration')
}

// Try the standard cursor directly when the root and payload need no
// normalization. Complex inputs use the existing compatibility scanner.
fn xml_parse_literal_document(source string, borrow_text bool) ?Document {
	// Large payloads already take the compatibility scanner's bulk text path.
	if source.len > 256 * 1024 || !source.starts_with('<') || source.len < 3
		|| source[1] in [`/`, `!`, `?`]
		|| source.contains_u8(`&`) {
		return none
	}
	mut state := ?&XMLLiteralParseState(none)
	mut handler := ?vxml.XMLInlineMarkup(none)
	// An inline declaration or processing instruction requires one of these
	// bytes. Plain documents can skip allocating a callback and its state.
	if source.contains_u8(`!`) || source.contains_u8(`?`) {
		mut inline_state := &XMLLiteralParseState{}
		callback := fn [mut inline_state] (input string, start int) !vxml.XMLInlineMarkupResult {
			return inline_state.inline_markup(input, start)
		}
		state = inline_state
		handler = callback
	}
	parsed, consumed := vxml.XMLDocument.from_string_with_consumed(source,
		preserve_text: true
		strict_markup: true
		inline_markup: handler
		borrow_text:   borrow_text
	) or { return none }
	if !xml_is_only_space(source.substr_unsafe(consumed, source.len)) {
		return none
	}
	return Document{
		children:      [vxml.XMLNodeContents(parsed.root)]
		marker:        '!'
		special_nodes: if inline_state := state {
			inline_state.special_nodes
		} else {
			[]SpecialNode{}
		}
	}
}
