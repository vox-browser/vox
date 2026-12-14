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
