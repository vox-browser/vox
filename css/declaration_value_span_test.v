module css

fn declaration_span_lookahead_oracle(input ParserTokenStream, nested ParserNested) int {
	mut stream := input
	for !stream.next_token().is(.end_of_file) && !stream.next_token().is(.semicolon)
		&& !(nested == .yes && stream.next_token().is(.close_curly)) {
		stream.discard_a_token()
	}
	return stream.index
}

fn test_declaration_span_scan_matches_lookahead_at_every_boundary() {
	for source in ['red;tail', '1px fn(2;3) [a;b]; tail', 'a } b; c',
		'var(--x, "日本語;}")', ''] {
		values := parse_component_values_for_value_logic(source)
		for index in 0 .. values.len + 2 {
			for nested in [ParserNested.no, .yes] {
				stream := ParserTokenStream{values: values, index: index}
				assert declaration_value_span_end(&stream, nested)
					== declaration_span_lookahead_oracle(stream, nested)
				assert stream.index == index
			}
		}
	}
}

fn test_declaration_span_scan_distinguishes_tokens_from_raw_text_and_nested_components() {
	values := [ComponentValue.new('; }'),
		ComponentValue.from_function(Function{name: 'f', value: [
			ComponentValue.from_token(Token.create(.semicolon, ';'))]}),
		ComponentValue.from_block(SimpleBlock{value: [
			ComponentValue.from_token(Token.create(.close_curly, '}'))]}),
		ComponentValue.from_token(Token.create(.close_curly, '}')),
		ComponentValue.from_token(Token.create(.semicolon, ';')),
		ComponentValue.from_token(Token{type_: .end_of_file}),
		ComponentValue.from_token(Token.create_ident('tail', 'tail'))]
	stream := ParserTokenStream{values: values}
	assert declaration_value_span_end(&stream, .yes) == 3
	assert declaration_value_span_end(&stream, .no) == 4
	assert declaration_value_span_end(&ParserTokenStream{values: values, index: 5}, .no) == 5
	assert stream.values == values
	assert stream.index == 0
}

fn test_plain_style_declarations_match_block_grammar() {
	for text in ['color:red;width:2px', '  ; a :  ;b: ; ', 'margin: 2px  3px ;',
		'width:calc(2px + var(--gap));content:"a;b!";', 'color:red;color:blue;',
		'grid-template-columns:[a] 1fr [b];a:url("data:x;y")', r'c\6flor: green'] {
		values := parse_component_values_for_value_logic(text)
		fast := plain_style_declarations(values) or { panic(text) }
		mut parser := RuleSelectorParser{rule_context: [.style]}
		mut stream := ParserTokenStream.from_values(values)
		rules := parser.consume_a_blocks_contents(mut stream)
		assert rules.len == 1
		expected := rules[0] as DeclarationList
		assert fast.len == expected.declarations.len
		for index, declaration in fast {
			other := expected.declarations[index]
			assert declaration.name == other.name
			assert declaration.important == other.important
			assert parser_component_values_original_text(declaration.value)
				== parser_component_values_original_text(other.value)
		}
	}
}

fn test_plain_style_declarations_leave_special_syntax_to_full_parser() {
	for text in ['--a:1px', '--:x', 'color:red !important', 'color:red; & .nested { width:2px }',
		'a:hover {color:red}', 'p { color:red }', 'bad; color:red', '@media all {}'] {
		assert plain_style_declarations(parse_component_values_for_value_logic(text)) == none, text
	}
}
