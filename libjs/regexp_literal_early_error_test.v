module libjs

fn test_invalid_regexp_literals_are_source_errors_even_in_unevaluated_code() {
	for body in ['function unused() { return /(/; }', 'function unused() { return /x/uv; }',
		'if (false) { /[z-a]/; }', 'class Unused { field = /[a&&]/v; }',
		r'function unused() { return /\q/u; }'] {
		source := 'globalThis.effect = true;\n' + body
		parsed := parse_source(source, .script)
		assert parsed.diagnostics.len == 1, body
		diagnostic := parsed.diagnostics[0]
		assert diagnostic.message.starts_with('Invalid regular expression:'), body
		assert diagnostic.line == 2 && diagnostic.column == u32(body.index('/') or { panic(body) } + 1), body
	}
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	if mut script := Script.parse('globalThis.effect = true; function unused() { return /(/; }',
		vm.realm(), 'bad-regexp.js', unsafe { nil }) {
		vm.run_with_limits(mut script, ExecutionLimits{})!
		assert false, 'The script must be rejected before evaluation'
	}
	assert vm.global_object().get(mut vm, PropertyName.from_str('effect'))!.is_undefined()
}

fn test_regexp_literal_validation_accepts_valid_lookarounds_and_unicode_modes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := r'/\q/.test("q") && /(?<=a)b(?=c)/.test("abc") && /\p{Letter}/u.test("É") && /[[a-z]&&[^q]]/v.test("a")'
	mut script := Script.parse(source, vm.realm(), 'valid-regexp.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{})!.as_bool()
}
