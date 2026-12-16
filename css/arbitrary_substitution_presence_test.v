module css

fn test_parser_collects_nested_arbitrary_substitution_function_presence() {
	values := parse_component_values_for_value_logic('calc(1px + var(--x)) [ENV(foo)] { inherit(--y, attr(data-x)) } if(style(--a): 1px)')
	mut presence := SubstitutionFunctionsPresence{}
	collect_arbitrary_substitution_function_presence(values, mut presence) or { panic(err) }

	assert presence.attr
	assert presence.env
	assert presence.if_
	assert presence.inherit
	assert presence.var
}

fn test_parser_ignores_non_substitution_function_names() {
	values := parse_component_values_for_value_logic('variable(--x) environment(foo)')
	mut presence := SubstitutionFunctionsPresence{}
	collect_arbitrary_substitution_function_presence(values, mut presence) or { panic(err) }

	assert !presence.has_any()
}

fn test_plain_var_validation_matches_recursive_parser_and_preserves_prior_flags() {
	for text in ['var(--x)', 'VAR(--Color)', 'var(--é)', 'var( --x )', 'var(--x, env(foo))',
		'var(--x,)', 'var(--)', 'var()', 'var(x)', 'var(--x --y)', 'var(--x, env())',
		'var(--x) env()', 'calc(var(--x))', '--var(--x)', 'env(--x)'] {
		values := parse_component_values_for_value_logic(text)
		mut expected := SubstitutionFunctionsPresence{attr: true}
		mut actual := expected
		mut expected_error := ''
		mut actual_error := ''
		collect_substitution_presence_in_workspace(values, mut expected) or { expected_error = err.msg() }
		collect_arbitrary_substitution_function_presence(values, mut actual) or { actual_error = err.msg() }
		assert actual == expected, text
		assert actual_error == expected_error, text
		if values.len == 1 {
			mut single := SubstitutionFunctionsPresence{attr: true}
			mut single_error := ''
			collect_arbitrary_substitution_function_presence_from_component(values[0], mut single) or {
				single_error = err.msg()
			}
			assert single == expected, text
			assert single_error == expected_error, text
		}
	}
}

fn test_literal_var_arguments_require_valid_names_and_flat_fallbacks() {
	for text in ['--x', ' --色 ', '--x,', '--x, 1', '--x,0.5%', '--x,#fff',
		'--x, 1px solid red', '--x, "var(--literal)"'] {
		args := parse_component_values_for_value_logic(text)
		assert var_has_literal_arguments(args), text
		assert arbitrary_substitution_arguments_are_valid(.var_, args), text
	}
	for text in ['', '--', 'name,1', '--x --y', '--x, 1!important', '--x, ;',
		'--x, [var(--y)]', '--x, env(foo)', '--x, var(--y)', '--x, var()'] {
		assert !var_has_literal_arguments(parse_component_values_for_value_logic(text)), text
	}
}

fn test_nested_literal_var_preserves_sibling_flags_and_invalid_fallback_errors() {
	mut presence := SubstitutionFunctionsPresence{}
	collect_arbitrary_substitution_function_presence(parse_component_values_for_value_logic(
		'calc(VAR( --x, 1 ) * 5%) hsl(var(--hsl)/1) var(--y, env(foo)) attr(data-color)'),
		mut presence)!
	assert presence.var && presence.env && presence.attr
	for text in ['calc(var(--, 2))', 'var(--x, 1!important)', 'var(--x, var())'] {
		mut partial := SubstitutionFunctionsPresence{}
		collect_arbitrary_substitution_function_presence(parse_component_values_for_value_logic(
			'env(foo) var(--ok, 1) ${text} attr(data-later)'), mut partial) or {
			assert err.msg() == 'invalid arbitrary substitution function syntax'
			assert partial.env && partial.var && !partial.attr
			continue
		}
		assert false, text
	}
}

fn test_flat_functions_leave_substitutions_and_nested_blocks_to_grammar() {
	for text in ['rgb(1 2 3 / 50%)', 'calc(2px + 3px)', 'url("var(--x)")',
		'variable(--x)', 'rotate(0deg)'] {
		values := parse_component_values_for_value_logic(text)
		assert values.len == 1 && flat_ordinary_function(&values[0]), text
	}
	for text in ['VAR(--x)', 'env()', 'attr(x)', 'inherit(--x)', 'if()', '--f()',
		'calc(var(--x))', 'f([attr(x)])', 'rgb(1 2 env())', '[var(--x)]', 'red'] {
		values := parse_component_values_for_value_logic(text)
		assert values.len == 1 && !flat_ordinary_function(&values[0]), text
	}
}
