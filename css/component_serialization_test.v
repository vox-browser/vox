module css

fn test_component_serialization_nested_separators_and_escaped_names() {
	a := ComponentValue.from_token(Token.create_ident('a', 'a'))
	block := ComponentValue.from_block(SimpleBlock{
		token: Token.create(.open_paren, '(')
		value: [a, a]
	})
	call := ComponentValue.from_function(Function{name: 'x y', value: [a, block, a]})
	assert serialize_a_series_of_component_values([a, call, a]) == 'a/**/x\\ y(a/**/(a/**/a)a)a'
	assert call.to_string() == 'x\\ y(a/**/(a/**/a)a)'
	assert block.to_string() == '(a/**/a)'
	assert serialize_a_series_of_component_values([]) == ''
	assert serialize_a_series_of_component_values(parse_component_values_for_value_logic('foo([a]{b}bar())')) == 'foo([a]{b}bar())'
}

fn test_component_serialization_token_boundaries() {
	for left, right_set in {
		'a': ['b', '1', '1px', '1%', 'fn()', '-', '(x)']
		'1': ['b', '2', '2px', '2%', 'fn()', '%']
		'1px': ['b', '2', '2px', '2%', 'fn()', '-']
		'@': ['b', 'fn()', '-']
		'#': ['b', '1', '-']
		'+': ['1', '1%', '1px']
		'.': ['1', '1%', '1px']
		'/': ['*']
	} {
		for right in right_set {
			first := parse_component_values_for_value_logic(left)[0]
			second := parse_component_values_for_value_logic(right)[0]
			assert serialize_a_series_of_component_values([first, second]) == first.to_string() + '/**/' + second.to_string()
		}
	}
	for pair in [['@', '1'], ['1', '-'], ['#', '(x)'], ['a', '%'], ['/', 'a'], ['fn()', 'b']] {
		first := parse_component_values_for_value_logic(pair[0])[0]
		second := parse_component_values_for_value_logic(pair[1])[0]
		assert !component_values_need_comment_between(first, second)
	}
}
