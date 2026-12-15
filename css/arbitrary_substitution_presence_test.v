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
