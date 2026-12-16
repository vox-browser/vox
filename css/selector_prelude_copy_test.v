module css

import platform

// The direct copy either declines or produces exactly what the general
// serializer would, including signs, escapes, quotes and trimmed whitespace.
fn test_direct_selector_prelude_matches_the_general_serializer() {
	sources := [
		'.card > .child', '  #main .item:hover  ', 'a[href^="https"]', 'li:nth-child(2n+1)',
		':is(.a, .b):not([hidden])', 'div::before', '.btn.-primary', 'input[type=text i]',
		'.a\\:b', '#\\31 23', '.é', "a[title='x']", 'a[title="a\\"b"]', '.a /**/ .b', '.a\n\t.b',
		'[data-x="a b"]', ':nth-of-type(-n+3)', '.x:has(> .y + .z)', '*|*', 'svg|a',
		'.\\-foo', '.-1', ':--custom', '.a{', '[a=1.50]', '.w-1\\/2', '', '   ',
	]
	mut copied := 0
	mut buffer := [256]u8{}
	for source in sources {
		mut stream := ParserTokenStream.from_source(source, 'utf-8')
		mut parser := RuleSelectorParser{}
		for {
			parts := parser.consume_selector_component_span(mut stream)
			expected := parser_selector_prelude_to_string(parts).trim_space()
			unsafe {
				if direct := direct_selector_prelude_text(parts, &buffer[0], buffer.len) {
					assert direct == expected, source
					copied++
				}
			}
			if !stream.has_next_token() { break }
			stream.discard_a_token()
		}
	}
	assert copied >= 20
}

// Escaped identifiers and strings that need escaping stay on the general path.
fn test_direct_selector_prelude_declines_text_that_needs_escaping() {
	mut buffer := [256]u8{}
	for source in ['.a\\:b', '#\\31 23', 'a[title="a\\"b"]'] {
		stream := ParserTokenStream.from_source(source, 'utf-8')
		unsafe { assert direct_selector_prelude_text(stream.values, &buffer[0], buffer.len) == none, source }
	}
	stream := ParserTokenStream.from_source(' li:nth-child(2n+1) ', 'utf-8')
	unsafe {
		text := direct_selector_prelude_text(stream.values, &buffer[0], buffer.len) or { '' }
		assert text == 'li:nth-child(2n+1)'
	}
}

// Names spelled without an escape are recognized from their source span, and
// non-ASCII names need no escape either.
fn test_unescaped_selector_names_serialize_from_their_spelling() {
	mut buffer := [256]u8{}
	for source, expected in {
		'.é > #main':        '.é > #main'
		'a:not(.b)':         'a:not(.b)'
		'.\\61 b':           '.ab'
	} {
		stream := ParserTokenStream.from_source(source, 'utf-8')
		unsafe {
			text := direct_selector_prelude_text(stream.values, &buffer[0], buffer.len) or { 'declined' }
			assert text == expected, source
		}
	}
	stream := ParserTokenStream.from_source('.card:is(.x)', 'utf-8')
	for value in stream.values {
		if value.value is &Token && value.value.type_ == .ident {
			assert value.value.original_source_text_ == value.value.value
		} else if value.value is &Function {
			assert value.value.name_token.original_source_text_ == '${value.value.name}('
		}
	}
}

fn test_selector_list_member_keeps_only_the_original_memo_entry() {
	$if prealloc {
		mut owner := platform.new_arena('selector member test')
		defer { owner.release() }
		entry := owner.enter()
		defer { owner.leave(entry) }
		mut parser := RuleSelectorParser{}
		source := '.${"card".repeat(43)}:hover'
		long_source := '.${"long".repeat(100)}:hover'
		long_tokens := ParserTokenStream.from_source(long_source, 'utf-8')
		short_tokens := ParserTokenStream.from_source(source, 'utf-8')
		bad_tokens := ParserTokenStream.from_source('.bad >', 'utf-8')
		mut stream := ParserTokenStream.from_values(bad_tokens.values)
		invalid := parser.parse_selector_list_member(mut stream, .standalone, .forgiving)?
		stream = ParserTokenStream.from_values(long_tokens.values)
		long := parser.parse_selector_list_member(mut stream, .standalone, .standard)?
		stream = ParserTokenStream.from_values(short_tokens.values)
		short := parser.parse_selector_list_member(mut stream, .standalone, .standard)?
		before := owner.usage().used
		for _ in 0 .. 128 {
			stream = ParserTokenStream.from_values(short_tokens.values)
			again := parser.parse_selector_list_member(mut stream, .standalone, .standard)?
			assert voidptr(again.data_) == voidptr(short.data_)
		}
		assert owner.usage().used - before < 4096
		assert invalid.text() == '.bad >'
		assert invalid.compound_selectors()[0].simple_selectors[0].invalid_text() == '.bad >'
		assert long.serialize() == long_source
		assert short.serialize() == source
	}
}

fn test_selector_prelude_capacity_reserves_terminator_and_preserves_guard_bytes() {
	for source in ['.card', ':is(.one,:not(.two))', 'a[title="abc"]', '.é', '.' + 'x'.repeat(254)] {
		stream := ParserTokenStream.from_source(source, 'utf-8')
		expected := parser_selector_prelude_to_string(stream.values).trim_space()
		for capacity in 0 .. expected.len + 2 {
			mut buffer := [258]u8{init: 0xab}
			unsafe {
				if text := direct_selector_prelude_text(stream.values, &buffer[1], capacity) {
					assert capacity == expected.len + 1
					assert text == expected
					assert buffer[capacity] == 0
				} else {
					assert capacity <= expected.len
				}
			}
			assert buffer[0] == 0xab
			assert buffer[capacity + 1] == 0xab
		}
	}
}
