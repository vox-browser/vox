module libjs

fn test_direct_receiver_references_do_not_imply_an_environment_capture() {
	for source in ['class A {}', 'class B extends A {}', 'class B extends A { constructor() { super(); } }',
		'class B extends A { m() { return super.x; } }', 'function f() { return new.target; }'] {
		parsed := parse_source(source, .script)
		ast := parsed.dump_ast()!
		assert ast.contains('[uses-this]'), ast
		assert !ast.contains('[uses-this-from-environment]'), ast
	}
}

fn test_receiver_capture_stops_at_the_function_that_owns_it() {
	for reference in ['this', 'new.target'] {
		parsed := parse_source('function outer() { function inner() { return () => ${reference}; } }',
			.script)
		ast := parsed.dump_ast()!
		assert ast.contains('FunctionDeclaration "outer" @1:1'), ast
		assert ast.contains('FunctionDeclaration "inner" [uses-this] [uses-this-from-environment]'), ast
		assert ast.count('[uses-this-from-environment]') == 2, ast
	}
	parsed := parse_source('class B extends A { m() { return () => super.x; } }', .script)
	ast := parsed.dump_ast()!
	assert ast.count('[uses-this-from-environment]') == 2, ast
}
