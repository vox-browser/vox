module libjs

fn test_lexer_reuses_lookahead_without_advancing_the_current_token() {
	mut lexer := Lexer.new(utf16('let\r\nvalue = 1'), 1, 0)
	assert lexer.next().token_type == .let_kw
	lexer.save_state()
	lookahead := lexer.peek()
	assert lexer.has_lookahead
	assert lexer.peek().value_start == lookahead.value_start
	assert lexer.current_token_type == .let_kw
	assert lookahead.token_type == .identifier
	assert lookahead.line_number == 2
	assert lookahead.line_column == 1
	assert lookahead.trivia_has_line_terminator
	assert lexer.next().value_start == lookahead.value_start
	assert lexer.peek().token_type == .equals
	lexer.load_state()
	assert lexer.next().token_type == .identifier
	assert lexer.next().token_type == .equals
	assert lexer.next().token_type == .numeric_literal
	assert lexer.next().token_type == .eof
}

fn test_lookahead_retains_decoded_identifiers_and_invalid_token_messages() {
	mut lexer := Lexer.new(utf16(r'\u0065val 1e+'), 1, 0)
	identifier := lexer.peek()
	assert identifier.token_type == .identifier
	assert lexer.next().value_start == identifier.value_start
	invalid := lexer.peek()
	assert invalid.token_type == .invalid
	assert lexer.next().value_start == invalid.value_start
	assert lexer.next().token_type == .eof
	assert identifier.identifier_value != unsafe { nil }
	assert utf16_equals_ascii(identifier.identifier_value.as_slice(), 'eval')
	assert invalid.message != unsafe { nil }
	assert invalid.message.text == 'Invalid numeric literal'
}

fn test_lexer_peek_preserves_template_interpolation_state() {
	mut lexer := Lexer.new(utf16(r'`a${{}}b` + 1'), 1, 0)
	assert lexer.peek().token_type == .template_literal_start
	assert lexer.next().token_type == .template_literal_start
	for kind in [TokenType.template_literal_string, .template_literal_expr_start, .curly_open,
		.curly_close, .template_literal_expr_end, .template_literal_string, .template_literal_end,
		.plus, .numeric_literal, .eof] {
		assert lexer.peek().token_type == kind
		assert lexer.peek().token_type == kind
		assert lexer.next().token_type == kind
	}
}

fn test_lexer_lookahead_respects_regex_reinterpretation_and_comment_mode() {
	mut lexer := Lexer.new(utf16('value /[a]/gi + 1'), 1, 0)
	assert lexer.next().token_type == .identifier
	assert lexer.next().token_type == .slash
	assert lexer.peek().token_type == .bracket_open
	assert lexer.force_slash_as_regex().token_type == .regex_literal
	assert lexer.next().token_type == .regex_flags
	assert lexer.next().token_type == .plus

	mut comments := Lexer.new(utf16('<!-- ignored\nvalue'), 1, 0)
	assert comments.peek().token_type == .identifier
	comments.disallow_html_comments()
	assert comments.next().token_type == .less_than
}

fn test_short_tokens_match_general_scanner_including_trivia_and_lookahead() {
	for source in ['const abc123=foo.bar;return _x$1', 'instanceof;instanceofx;in;of;async',
		'longNameé;abc𐐀;abc\x00def', r'varname\u0065;ret\u0075rn', '/foo/gim;abc',
		'abc\r\nxyz;yield/*a*/let', r'`prefix${identifier}`', 'longerThanAnyKeyword',
		'(a,b)=>{x:[y];~z}', 'a0;_x;$;xé;a𐐀;y', 'a\r\n b/*c*/;d',
		r'a\u0062;\u0061;#x', '/a/g;/a/ig;x', r'`a${{x:y}}`', 'a', 'a\x00b',
		'a.b?.c??=d=>e===f!==g', 'x>>>=1;y>>=2;z<<=3', 'a...b..c.3?.4:5',
		'0;123456;009;077;123', '0x10;0b11;0o77;1_000;123n;0n;1.2;1e-3;0E4',
		'0x;1e+;1_;0.3;12é;1..x;33/*x*/;2+4', r'`a${123+"s"}`',
		'"a";"";"é𐐀";"a\x00b"', r"'a\'b';'\\';'unterminated", '"a\\\r\nb";42',
		'"a\\\nb";x', '"a\nb";x', '"unterminated\\', "'single';'end'",
		'x+=y++**=z&&=b||=c%=d^=e|=f&=g', 'a/b/=c//x\n/xy/gi',
		'<!--comment\na-->b\n-->next\nc', 'x=Ľ+ġ;é.𐐀', r'`a${x?.y??.1}`'] {
		units := utf16(source)
		mut actual := Lexer.new(units, 3, 7)
		mut oracle := Lexer.new(units, 3, 7)
		for {
			expected := oracle.lex_general_token()
			assert actual.peek().token_type == expected.token_type
			token := actual.next()
			assert token.token_type == expected.token_type, source
			assert token.trivia_start == expected.trivia_start
			assert token.trivia_len == expected.trivia_len
			assert token.trivia_has_line_terminator == expected.trivia_has_line_terminator
			assert token.value_start == expected.value_start && token.value_len == expected.value_len
			assert token.line_number == expected.line_number && token.line_column == expected.line_column
			assert actual.position == oracle.position && actual.current_code_unit == oracle.current_code_unit
			assert actual.eof == oracle.eof
			if expected.token_type == .eof { break }
		}
	}
}

fn test_short_operator_scan_respects_module_comment_mode_and_ambiguous_prefixes() {
	for source in ['<!--x', '-->y', '>>>=', '?.5', '...', '.', '!=', '===', '??=', '/x/i', '/*x*/='] {
		for comments in [false, true] {
			units := utf16(source)
			mut actual := Lexer.new(units, 1, 0)
			mut oracle := Lexer.new(units, 1, 0)
			if !comments {
				actual.disallow_html_comments()
				oracle.disallow_html_comments()
			}
			for {
				expected := oracle.lex_general_token()
				token := actual.next()
				assert token.token_type == expected.token_type, source
				assert token.value_start == expected.value_start && token.value_len == expected.value_len
				assert token.trivia_len == expected.trivia_len
				assert actual.line_column == oracle.line_column && actual.position == oracle.position
				if token.token_type == .eof { break }
			}
		}
	}
}
