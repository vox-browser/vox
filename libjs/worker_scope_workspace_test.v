module libjs

import platform

fn check_parser_scope_on_worker() bool {
	assert !platform.arena_thread_is_current()
	parsed := parse_source('export function outer() {
		let captured = 1, local = 2;
		function read() { return captured; }
		return read() + local;
	}', .module)
	assert !parsed.has_errors()
	ast_text := parsed.dump_ast_with_bindings() or { panic(err) }
	assert ast_text.contains('Identifier "local" [variable:0] (let)')
	assert !ast_text.contains('Identifier "captured" [variable:')
	invalid := parse_source('export function invalid() { let x; let x; }', .module)
	assert invalid.has_errors()
	assert invalid.diagnostics[0].message.contains("'x'")
	return true
}

fn test_worker_retires_scope_analysis_without_losing_ast_or_diagnostics() {
	worker := spawn check_parser_scope_on_worker()
	assert worker.wait()
}
