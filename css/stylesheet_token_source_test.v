module css

import dom

fn assert_stylesheet_components_equal(left ComponentValue, right ComponentValue) {
	assert left.attr_tainted == right.attr_tainted
	if left.value is &Token {
		assert left.token() == right.token()
	} else if left.value is &SimpleBlock {
		assert right.is_block()
		one := left.block()
		two := right.block()
		assert one.token == two.token
		assert one.end_token == two.end_token
		assert one.value.len == two.value.len
		for index, value in one.value { assert_stylesheet_components_equal(value, two.value[index]) }
	} else if left.value is &Function {
		assert right.is_function()
		one := left.function()
		two := right.function()
		assert one.name == two.name
		assert one.name_token == two.name_token
		assert one.end_token == two.end_token
		assert one.value.len == two.value.len
		for index, value in one.value { assert_stylesheet_components_equal(value, two.value[index]) }
	} else {
		assert false, 'unexpected tokenizer payload'
	}
}

fn test_stylesheet_direct_token_source_matches_array_tokenization_recursively() {
	inputs := ['', 'a{color:red}', '/*before*/\r\nβ\\31 { --x: f(a,[b],{c});content:"中😀" }',
		'@namespace svg url("urn:svg"); @media (width > 1px) {svg|a { width: calc(1px + 2%) }}',
		'a{content:"unterminated', 'a{ x:f([', 'a{ x:f()', 'f([a]) ] } )',
		'<!--a{color:red!important}-->', 'a{ x:url(bad"url);y:url(a\\ b);z:1e+2px }',
		'/*comment*/', 'a' + u8(0).ascii_str() + '{--x:\r\nb}']
	for input in inputs {
		for encoding in ['utf-8', 'windows-1252'] {
			expected := ParserTokenStream.from_tokens(Tokenizer.tokenize(input, encoding))
			actual := ParserTokenStream.from_source(input, encoding)
			assert actual.values.len == expected.values.len
			for index, value in expected.values { assert_stylesheet_components_equal(value, actual.values[index]) }
		}
	}
}

fn test_stylesheet_direct_source_preserves_context_deferred_declarations_and_cssom_ownership() {
	mut document := dom.Document.create(dom.URL{value: 'https://stylesheet-source.test/base/'})
	defer { document.finalize() }
	text := '@namespace s url("urn:s"); @layer base {s|a {--x:calc(1px + var(--y)); color:red!important; background:url(../image.png)}} @supports(display:grid){div{display:grid}}'
	for deferred in [false, true] {
		params := ParsingParams{document: document, mode: .svg_presentation_attribute}
		mut expected_parser := RuleSelectorParser.create(params, text, 'utf-8')
		expected_parser.defer_style_declarations = deferred
		mut actual_parser := RuleSelectorParser.create_for_stylesheet(params, text)
		actual_parser.defer_style_declarations = deferred
		assert actual_parser.tokens.len == 0
		expected := expected_parser.parse_as_css_stylesheet('https://stylesheet-source.test/style.css', none)
		mut actual := actual_parser.parse_as_css_stylesheet('https://stylesheet-source.test/style.css', none)
		assert actual.css_rules().length() == expected.css_rules().length()
		for index, rule in actual.css_rules().rules {
			assert rule.css_text() == expected.css_rules().rules[index].css_text()
			assert rule.parent_style_sheet? == actual
		}
		actual.insert_rule('p { color:blue }', u32(actual.rules.length()))!
		assert actual.rules.length() == expected.rules.length() + 1
	}
}

@[noinline]
fn stylesheet_owned_components() ParserTokenStream {
	return ParserTokenStream.from_source(('/*prefix*/'.repeat(1024)) + 'a{content:"β😀";--x:f([tail])}', 'utf-8')
}

fn test_stylesheet_component_spelling_outlives_released_tokenizer_storage() {
	stream := stylesheet_owned_components()
	gc_collect()
	assert stream.dump_string().trim_space() == 'a{content:"β😀";--x:f([tail])}'
	assert stream.values.any(it.is_ident('a'))
}

fn test_cssom_rule_stream_matches_decoded_tokens_and_rule_conversion() {
	params := ParsingParams{declared_namespaces: {'s': true}}
	surrogate := [u8(0xed), 0xa0, 0x80].bytestr()
	for text in ['', '\ufeffa{color:red}', '.x{content:"' + surrogate + '"}',
		'/*before*/\r\ns|a { --X: f(a,[b],{c}); content:"雪😀" }',
		'@media (width > 1px){.box{width:calc(2px + 1%)}}', '.a{color:red}.b{}',
		'a{--x:f([', 'a{content:"unterminated', '&:hover { color: blue }',
		'.x{' + 'color:red;'.repeat(100) + '}'] {
		expected := RuleSelectorParser.create_decoded(params, text)
		actual := RuleSelectorParser.for_cssom_rule(params, text)
		assert expected.tokens.len > 0
		assert (actual.tokens.len > 0) == retain_cssom_rule_tokens
		assert actual.token_stream.values.len == expected.token_stream.values.len
		for i, value in expected.token_stream.values {
			assert_stylesheet_components_equal(value, actual.token_stream.values[i])
		}
		for nested in [ParserNested.no, .yes] {
			mut reference := RuleSelectorParser.create_decoded(params, text)
			want := reference.parse_as_css_rule_with_nesting(nested)
			got := parse_css_rule_with_params_and_nesting(params, text, nested)
			if rule := want {
				result := got or { panic('missing rule') }
				assert result.css_text() == rule.css_text()
			} else {
				assert got == none
			}
		}
	}
}

fn test_streamed_top_level_components_across_initial_capacity() {
	for text in ['', '/**/', 'a', '.a{}', '.a {}', '.a,.b:hover{color:red}',
		'a{b:f([x])}'.repeat(128), '.a{b:f([x'] {
		reference := ParserTokenStream.from_tokens(Tokenizer.tokenize_decoded(text))
		stream := ParserTokenStream.from_filtered_source(text, false)
		assert stream.values.len == reference.values.len
		for i, value in reference.values {
			assert_stylesheet_components_equal(value, stream.values[i])
		}
	}
}
