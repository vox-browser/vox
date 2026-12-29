module libjs

fn test_mixed_declarations_keep_binding_order_and_captured_values() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		var α = 20, {left: [β]} = {left: [2]}, α;
		let γ = 3;
		const {part: ζ} = {part: 4}, δ = 5;
		function closure(seed) {
			var base = seed, {extra} = {extra: 2};
			{
				let x = 1;
				const [tail] = [δ];
				return () => base + extra + x + tail;
			}
		}
		α + β + γ + ζ + δ + closure(0)();
	', vm.realm(), 'mixed-declarations.js', unsafe { nil })!
	executable := script.compile(mut vm)!
	assert executable.global_bindings.map(it.name.str()) == ['α', 'β', 'closure', 'γ', 'ζ', 'δ']
	assert executable.global_bindings.filter(it.is_lexical).map(it.name.str()) == ['γ', 'ζ', 'δ']
	assert executable.global_bindings.filter(it.is_constant).map(it.name.str()) == ['ζ', 'δ']
	assert vm.run(mut script)!.as_i32() == 42
}

fn test_destructured_bound_names_and_uses_retain_declaration_kinds() {
	for keyword in ['var', 'let', 'const'] {
		parsed := parse_source('function f() { ${keyword} {outer: [zebra, {inner: alpha}], ...rest} = value; return zebra + alpha + rest; }',
			.script)
		ast_text := parsed.dump_ast_with_bindings()!
		for name in ['zebra', 'alpha', 'rest'] {
			lines := ast_text.split_into_lines().filter(it.contains('Identifier "${name}"'))
			assert lines.len == 2, ast_text
			assert lines.all(it.contains('(${keyword})')), ast_text
		}
		assert !ast_text.split_into_lines().any(it.contains('Identifier "outer"')
			&& it.contains('(${keyword})')), ast_text
		assert !ast_text.split_into_lines().any(it.contains('Identifier "inner"')
			&& it.contains('(${keyword})')), ast_text
	}
}

fn test_destructured_loop_bindings_and_body_uses_keep_lexical_metadata() {
	parsed := parse_source('function f(items) { for (const [zebra, alpha] of items) { zebra; alpha; } }',
		.script)
	ast_text := parsed.dump_ast_with_bindings()!
	assert ast_text.count('Identifier "zebra" [variable:0] (const)') == 2, ast_text
	assert ast_text.count('Identifier "alpha" [variable:1] (const)') == 2, ast_text
}

fn test_assignment_and_parameter_patterns_do_not_become_declarations() {
	parsed := parse_source('function f({zebra}) { ({zebra} = value); return zebra; }', .script)
	ast_text := parsed.dump_ast_with_bindings()!
	assert !ast_text.contains('(var)'), ast_text
	assert !ast_text.contains('(let)'), ast_text
	assert !ast_text.contains('(const)'), ast_text
}
