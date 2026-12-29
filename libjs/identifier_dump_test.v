module libjs

fn test_identifier_dump_keeps_positions_and_omits_binding_annotations() {
	parsed := parse_source('function f(x) { let y = x; return y + external; }', .script)
	ast := parsed.dump_ast()!
	assert ast.contains('Identifier "x" @1:12'), ast
	assert ast.contains('Identifier "y" @1:21'), ast
	assert ast.contains('Identifier "external" @1:39'), ast
	assert !ast.contains('[argument:')
	assert !ast.contains('[variable:')
	assert !ast.contains('[global]')
	assert !ast.contains('Identifier "y" (let)')
	diagnostics := parsed.dump_ast_with_bindings()!
	assert diagnostics.contains('Identifier "x" [argument:0]'), diagnostics
	assert diagnostics.contains('Identifier "y" [variable:0] (let)'), diagnostics
	assert diagnostics.contains('Identifier "external" [global]'), diagnostics
	assert parsed.dump_ast()! == ast
}

fn test_identifier_dump_does_not_include_eval_scope_bindings() {
	parsed := parse_source('function f(x) { eval("x"); return x; }', .script)
	ast := parsed.dump_ast()!
	assert ast.contains('[direct-eval]'), ast
	assert !ast.contains('[in-eval-scope]'), ast
}
