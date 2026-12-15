module css

import platform

fn assert_borrowed_spelling_components_equal(left ComponentValue, right ComponentValue) {
	assert left.attr_tainted == right.attr_tainted
	if left.is_token() {
		assert right.is_token() && left.token() == right.token()
	} else if left.is_block() {
		assert right.is_block()
		one := left.block()
		two := right.block()
		assert one.token == two.token && one.end_token == two.end_token
		assert one.value.len == two.value.len
		for index, child in one.value { assert_borrowed_spelling_components_equal(child, two.value[index]) }
	} else {
		assert left.is_function() && right.is_function()
		one := left.function()
		two := right.function()
		assert one.name == two.name && one.name_token == two.name_token && one.end_token == two.end_token
		assert one.value.len == two.value.len
		for index, child in one.value { assert_borrowed_spelling_components_equal(child, two.value[index]) }
	}
}

fn test_private_token_spans_preserve_decoding_positions_and_owned_exports() {
	source := '/*comment*/ .card { --size: calc(1rem + var(--gap, 2px)); content: "β😀"; width: 1/**/px; }'
	mut arena := platform.new_arena('borrowed spelling input')
	entry := arena.enter()
	borrowed := ParserTokenStream.from_transient_source(source.clone(), 'utf-8')
	arena.leave(entry)
	expected := ParserTokenStream.from_source(source, 'utf-8')
	assert borrowed.values.len == expected.values.len
	for index, value in borrowed.values {
		assert_borrowed_spelling_components_equal(value, expected.values[index])
	}
	owned := own_stylesheet_components(borrowed.values)
	arena.release()
	gc_collect()
	assert ParserTokenStream.from_values(owned).dump_string() == expected.dump_string()
	for value in owned {
		if value.is_token() {
			spelling := value.token().original_source_text()
			assert unsafe { spelling.str[spelling.len] } == 0
		}
	}
}

fn test_borrowed_stylesheet_preludes_and_spelling_keep_cssom_values_after_conversion() {
	for deferred in [false, true] {
		source := '@media (width > 1px) { .card, .other:hover { --size: calc(1rem + var(--gap, 2px)); content:"β😀"; width:1/**/px; } }'
		mut legacy := RuleSelectorParser.create(ParsingParams{}, source, 'utf-8')
		legacy.defer_style_declarations = deferred
		expected := legacy.parse_as_css_stylesheet('https://spelling.test/style.css', none)
		actual := parse_css_stylesheet_in_workspace(ParsingParams{}, source,
			'https://spelling.test/style.css', none, deferred)
		gc_collect()
		assert actual.rules.length() == expected.rules.length()
		assert actual.rules.rules[0].css_text() == expected.rules.rules[0].css_text()
	}
}

fn test_deferred_custom_tokens_keep_earlier_components_after_buffer_reuse() {
	inputs := ['0 calc(var(--saturation-factor, 1)*85.556%) 64.706%', 'a/**/b', '',
		'var(--name, [a b])', '1px !important', 'x'.repeat(256), 'a'.repeat(257),
		'β😀', 'a\r\nb', 'c\fd', 'x\x00y', 'url("test.png")', 'var(--unclosed', r'\41 b']
	mut buffer := DeferredCustomTokens{}
	mut values := [][]ComponentValue{}
	for input in inputs {
		values << buffer.parse(input)
	}
	for index, input in inputs {
		expected := parse_component_values_for_value_logic(input)
		assert values[index].len == expected.len
		for i, value in expected {
			assert_borrowed_spelling_components_equal(values[index][i], value)
		}
	}
}

fn test_deferred_custom_block_exports_values_before_scratch_retirement() {
	mut parser := RuleSelectorParser{}
	mut properties := CSSStyleProperties{}
	mut sources := []DeferredPropertySource{}
	for i in 0 .. 48 {
		sources << pack_deferred_property_source('--tone-${i}', 'calc(var(--base, 1) * ${i}%)', .no)
	}
	sources << pack_deferred_property_source('height', '12px', .no)
	sources << pack_deferred_property_source('--tone-0', 'red', .yes)
	sources << pack_deferred_property_source('--tone-0', 'blue', .no)
	parser.write_source_declarations(sources, mut properties)
	gc_collect()
	assert properties.get_property_value('height') == '12px'
	assert properties.get_property_value('--tone-0') == 'red'
	assert properties.get_property_priority('--tone-0') == 'important'
	for i in 1 .. 48 {
		assert properties.get_property_value('--tone-${i}') == 'calc(var(--base, 1) * ${i}%)'
	}
}

fn test_deferred_custom_index_matches_whole_spellings_and_keeps_declaration_indices() {
	mut cache := DeferredCustomValueIndex{}
	mut buffer := DeferredCustomTokens{}
	mut declarations := [Declaration{name: 'width'}]
	for text in ['var(--a)', 'var( --a )', 'var(--a/**/)', 'var(--a)', 'var( --a )'] {
		values := cache.components(text, declarations, mut buffer)
		declarations << Declaration{name: '--x', value: values}
	}
	assert cache.hits == 2
	assert declarations[1].value.data == declarations[4].value.data
	assert declarations[2].value.data == declarations[5].value.data
	assert declarations[3].value.data != declarations[1].value.data
}

fn test_short_custom_tokens_reuse_only_exact_nonempty_spellings() {
	mut cache := DeferredCustomValueIndex{}
	mut buffer := DeferredCustomTokens{}
	mut declarations := []Declaration{}
	for text in ['', '0', '00', '1px', '1PX', '0', '1px', '', '#abcdef', '#abcdef'] {
		values := cache.components(text, declarations, mut buffer)
		declarations << Declaration{name: '--x', value: values}
	}
	assert declarations[1].value.data != declarations[2].value.data
	assert declarations[3].value.data != declarations[4].value.data
	if retokenize_short_custom_values {
		assert cache.hits == 0
	} else {
		assert cache.hits == 3
		assert declarations[1].value.data == declarations[5].value.data
		assert declarations[3].value.data == declarations[6].value.data
		assert declarations[8].value.data == declarations[9].value.data
	}
}

fn test_repeated_custom_spellings_export_independent_values_and_priorities() {
	for spelling in ['0', '16px', '#abcdef', 'calc(var(--x, 2px) + 1px)', 'var(--theme-text)', 'hsl(var(--tone)/0.25)'] {
		check_repeated_custom_spelling(spelling)
	}
}

fn check_repeated_custom_spelling(spelling string) {
	mut parser := RuleSelectorParser{}
	mut properties := CSSStyleProperties{}
	mut sources := []DeferredPropertySource{}
	for i in 0 .. 40 {
		sources << pack_deferred_property_source('--size-${i}', spelling, if i == 1 {
			Important.yes
		} else {
			Important.no
		})
	}
	sources << pack_deferred_property_source('--size-1', '12px', .no)
	parser.write_source_declarations(sources, mut properties)
	gc_collect()
	first := properties.custom_property('--size-0') or { panic('first') }
	second := properties.custom_property('--size-1') or { panic('second') }
	assert first.important == .no && second.important == .yes
	assert first.value.css_text == spelling && second.value.css_text == spelling
	assert voidptr(first.value) != voidptr(second.value)
	a := typed_style_value_logic_from_dom(first.value) or { panic('first value') }
	b := typed_style_value_logic_from_dom(second.value) or { panic('second value') }
	assert a is UnresolvedStyleValue
	assert b is UnresolvedStyleValue
	assert a.tokens.data != b.tokens.data
	assert_borrowed_spelling_components_equal(a.tokens[0], b.tokens[0])
}

fn test_plain_var_components_match_tokenizer_spelling_and_positions() {
	mut buffer := DeferredCustomTokens{}
	for text in ['var(--x)', 'var(--1)', 'var(---)', 'var(--TEXT_1-2)', 'var(--' + 'a'.repeat(249) + ')'] {
		values := plain_var_components(text) or { panic(text) }
		expected := parse_component_values_for_value_logic(text)
		assert values.len == 1 && expected.len == 1
		assert_borrowed_spelling_components_equal(values[0], expected[0])
	}
	for text in ['', 'var(--)', 'var(--x', 'var(--x) ', 'VAR(--x)', 'var(--x, red)',
		'var( --x)', 'var(--x/**/)', 'var(--é)', r'var(--\41 b)', 'var(--x) var(--y)',
		'var(--x\x00y)', 'var(--' + 'a'.repeat(250) + ')'] {
		assert plain_var_components(text) == none
		values := buffer.parse(text)
		expected := parse_component_values_for_value_logic(text)
		assert values.len == expected.len
		for i, value in expected { assert_borrowed_spelling_components_equal(values[i], value) }
	}
}

fn test_variable_color_components_preserve_nested_spans_and_numeric_types() {
	mut buffer := DeferredCustomTokens{}
	for text in ['hsl(var(--x)/1)', 'rgb(var(--RED_2)/0)', 'hsl(var(--hsl)/0.125)',
		'rgb(var(--3)/0.90)', 'hsl(var(--tone)/0.123456789)'] {
		expected := parse_component_values_for_value_logic(text)
		values := variable_color_components(text) or { panic(text) }
		assert values.len == 1 && expected.len == 1
		assert_borrowed_spelling_components_equal(values[0], expected[0])
		owned := own_stylesheet_components(buffer.parse(text))
		assert_borrowed_spelling_components_equal(owned[0], expected[0])
	}
	for text in ['hsl(var(--x)/)', 'hsl(var(--x)/0.)', 'rgb(var(--x)/.5)',
		'hsl(var(--x)/1e2)', 'rgb(var(--x)/20%)', 'hsl(var(--x, red)/1)',
		'hsl(var(--x) /1)', 'hsl(var(--é)/1)', r'rgb(var(--\41)/1)',
		'hsl(var(--x)/0.3/**/)', 'hsl(var(--x)/0.2) extra', 'rgb(var(--x)/0.1/2)'] {
		assert variable_color_components(text) == none
		values := buffer.parse(text)
		expected := parse_component_values_for_value_logic(text)
		assert values.len == expected.len
		for i, value in expected { assert_borrowed_spelling_components_equal(values[i], value) }
	}
}
