module libjs

fn test_private_identifier_must_bind_to_in_before_the_outer_operator() {
	for op in ['**', '*', '+', '<<', '<', 'in', '** 3 **'] {
		source := 'class C { #field; f(o) { return 2 ${op} #field in o; } }'
		parsed := parse_source(source, .script)
		assert parsed.has_errors(), source
		assert parsed.diagnostics[0].message == 'A private name can only be the left side of `in`'
	}
	for expr in ['2 ** (#field in o)', 'true === #field in o', '#field in o', 'o.#field ** 2'] {
		source := 'class C { #field; f(o) { return ${expr}; } }'
		parsed := parse_source(source, .script)
		assert !parsed.has_errors(), source
	}
}
