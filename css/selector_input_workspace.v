module css

import platform

// Selector graphs and memo keys own their text. The source used to validate
// or look up a selector only has to live until that lookup finishes.
fn (mut parser RuleSelectorParser) parse_selector_list_member(mut tokens ParserTokenStream,
	mode ParserSelectorType, parsing_mode SelectorParsingMode) ?Selector {
	mut parts := []ComponentValue{}
	if !disable_borrowed_selector_spans {
		parts = parser.consume_selector_component_span(mut tokens)
		mut short_source := [256]u8{}
		unsafe {
			// Pass the fixed array as a buffer so V keeps it on the stack.
			if text := direct_selector_prelude_text(parts, &u8(short_source), short_source.len) {
				return parser.parse_selector_member_text(text, mode, parsing_mode)
			}
		}
	}
	scratch := platform.begin_thread_scratch('selector input')
	defer { scratch.finish() }
	if disable_borrowed_selector_spans {
		parts = parser.consume_selector_component_span(mut tokens)
	}
	text := parser_selector_prelude_to_string(parts).trim_space()
	scratch.leave()
	return parser.parse_selector_member_text(text, mode, parsing_mode)
}

fn (mut parser RuleSelectorParser) parse_selector_member_text(text string, mode ParserSelectorType,
	parsing_mode SelectorParsingMode) ?Selector {
	if text.len == 0 {
		if parsing_mode == .forgiving { return selector_from_text('') }
		return none
	}
	if selector := parser.parse_memoized_rule_selector(text, mode) { return selector }
	if parsing_mode == .forgiving {
		owned := text.clone()
		return create_selector(owned, [CompoundSelector{
			simple_selectors: [invalid_simple_selector(owned)]
		}])
	}
	return none
}

fn (mut parser RuleSelectorParser) consume_selector_component_span(mut tokens ParserTokenStream) []ComponentValue {
	if disable_borrowed_selector_spans {
		return parser.consume_a_list_of_component_values(mut tokens, TokenType.comma, .no)
	}
	start := tokens.index
	for tokens.has_next_token() && !tokens.next_token().is(.comma) {
		tokens.discard_a_token()
	}
	if borrowed_selector_span_diagnostics && !borrowed_selector_span_reported {
		borrowed_selector_span_reported = true
		eprintln('Vox selector input: borrowed immutable component span')
	}
	return tokens.values[start..tokens.index]
}
