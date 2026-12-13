module libjs

fn test_lexer_keyword_lookup_preserves_keyword_and_identifier_tokens() {
	source := utf16(r'const c\u006fnst cůnst c\u016fnst constable true false null instanceof')
	mut lexer := Lexer.new(source, 1, 0)
	assert lexer.next().token_type == .const_kw
	escaped_keyword := lexer.next()
	assert escaped_keyword.token_type == .escaped_keyword
	assert escaped_keyword.identifier_value != unsafe { nil }
	assert escaped_keyword.identifier_value.as_slice() == utf16('const')
	assert lexer.next().token_type == .identifier
	escaped_identifier := lexer.next()
	assert escaped_identifier.token_type == .identifier
	assert escaped_identifier.identifier_value != unsafe { nil }
	assert escaped_identifier.identifier_value.as_slice() == utf16('cůnst')
	assert lexer.next().token_type == .identifier
	assert lexer.next().token_type == .bool_literal
	assert lexer.next().token_type == .bool_literal
	assert lexer.next().token_type == .null_literal
	assert lexer.next().token_type == .instanceof_kw
	assert lexer.next().token_type == .eof
}

fn test_keyword_lookup_checks_the_full_utf16_spelling() {
	for word in 'async await break case catch class const continue debugger default delete do else enum export extends false finally for function if import in instanceof let new null return super switch this throw true try typeof var void while with yield'.split(' ') {
		original := keyword_from_str_by_length(utf16(word)) or { panic('Unknown keyword: ${word}') }
		assert keyword_from_str_by_initial(utf16(word)) or { TokenType.invalid } == original

		mut changed := utf16(word)
		// The initial code unit must match in full.
		changed[0] += 0x100
		assert keyword_from_str_by_initial(changed) == none

		changed = utf16(word)
		changed[changed.len - 1] += 0x100
		assert keyword_from_str_by_initial(changed) == none
	}
	mut lexer := Lexer.new(utf16(r'Ŵhis \u0174his instanceofx functionName'), 1, 0)
	for _ in 0 .. 4 {
		assert lexer.next().token_type == .identifier
	}
	assert lexer.next().token_type == .eof
}
