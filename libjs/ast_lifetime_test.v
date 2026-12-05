module libjs

import strings

fn test_syntax_payloads_share_one_value_selected_by_the_node_tag() {
	assert sizeof(ExpressionValue) == sizeof(f64)
	assert sizeof(StatementValue) == sizeof(voidptr)
	assert sizeof(ExpressionKind) <= sizeof(ExpressionValue) + 2 * sizeof(voidptr) + sizeof(u64)
	assert sizeof(StatementKind) <= sizeof(StatementValue) + 5 * sizeof(voidptr) + 6 * sizeof(u32)
	value := ExpressionKind{tag: .numeric_literal, numeric_value: 1.25}
	assert value.numeric_value == 1.25
	assert value.identifier() == none
	assert value.call_data() == none
	block := StatementKind{tag: .block, scope_payload: ScopeData.new_shared()}
	assert block.scope() != none
	assert block.func_name() == none
	assert block.try_data() == none
}

fn test_binding_patterns_outlive_nested_parser_lists() {
	assert sizeof(BindingPatternBinding) == sizeof(voidptr)
	assert sizeof(BindingPatternVarTarget) == sizeof(voidptr)
	source := '
		function make(base, {value = (({n} = {n:3}, offset = 2) =>
			base + n + offset)()} = {}, last = 1) {
			let first = 1, {answer} = {answer: (() => {
				let [x, y] = [value, last];
				return x + y;
			})()}, final = 0;
			return () => answer + first + final;
		}
		make(35);
	'
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'nested-bindings.js', unsafe { nil })!
	for _ in 0 .. 10 {
		assert !parse_source('let [a, b] = [1, 2]; function f({x}, y = 3){return x + y}', .script).has_errors()
	}
	function := vm.run(mut script)!
	assert call(mut vm, function, js_undefined(), [])!.as_i32() == 42
}

fn test_identifier_names_survive_growth_of_the_parser_name_table() {
	mut names := ParserNames{}
	first := names.intern(utf16('shared'))
	units := [u16(55), 0xd800, 0, 0x00e9, 56]
	spanning := names.intern(units[1..4])
	identifier := Identifier.with_name(SourceRange{}, first.text)
	for index in 0 .. 1024 { names.intern(utf16('other${index}')) }
	again := names.intern(utf16('shared'))
	assert voidptr(identifier.name) == voidptr(again.text)
	assert identifier.name_string() == 'shared'
	copied := [u16(0xd800), 0, 0x00e9]
	assert voidptr(spanning.text) == voidptr(names.intern(copied).text)
	assert spanning.text.code_units() == copied
}

fn test_large_syntax_lists_remain_usable_after_parser_scratch_is_released() {
	count := 2500
	mut source := strings.new_builder(count * 60)
	source.write_string('function argc(){return arguments.length} var wide=[')
	for i in 0 .. count { source.write_string('${i},') }
	source.write_string('];var object={')
	for i in 0 .. count { source.write_string('k${i}:${i},') }
	source.write_string('};var args=argc(')
	for i in 0 .. count {
		if i > 0 { source.write_string(',') }
		source.write_string('0')
	}
	source.write_string(');var comma=(')
	for _ in 0 .. count { source.write_string('0,') }
	source.write_string('42);var sum=0;')
	for _ in 0 .. count { source.write_string('sum+=1;') }
	source.write_string('sum+wide[${count - 1}]+object.k${count - 1}+args+comma')

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source.str(), vm.realm(), 'wide-lists.js', unsafe { nil })!
	result := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 500000})!
	assert result.as_i32() == 4 * count + 40
}

fn test_retained_ast_children_survive_nested_functions_and_later_parses() {
	parsed := parse_source('function outer(x) { const f = y => x + y; return f(123); }\nfunction later() { return "saved"; }', .script)
	assert !parsed.has_errors(), '${parsed.diagnostics}'
	for _ in 0 .. 10 {
		assert !parse_source('function other() { return 987; }', .script).has_errors()
	}
	ast_text := parsed.dump_ast()!
	assert ast_text.contains('BinaryExpression (+)'), ast_text
	assert ast_text.contains('Identifier "x"'), ast_text
	assert ast_text.contains('Identifier "y"'), ast_text
	assert ast_text.contains('NumericLiteral 123'), ast_text
	assert ast_text.contains('StringLiteral "saved"'), ast_text
	assert !ast_text.contains('987'), ast_text
}

fn test_scope_error_message_survives_parser_workspace_release() {
	parsed := parse_source('function invalid() { let duplicate; let duplicate; }', .script)
	assert parsed.has_errors()
	for _ in 0 .. 10 {
		assert !parse_source('function other() { let replacement = 42; }', .script).has_errors()
	}
	assert parsed.diagnostics.any(it.message == "Identifier 'duplicate' already declared")
}

fn test_retained_class_method_ast_keeps_identifier_and_call_children() {
	parsed := parse_source('var C = class MyClass { method() { return MyClass; } };\nfunction uses_class() { class Foo { method() { return new Foo(); } } return new Foo(); }', .script)
	assert !parsed.has_errors(), '${parsed.diagnostics}'
	ast_text := parsed.dump_ast()!
	assert ast_text.contains('Identifier "MyClass"'), ast_text
	assert ast_text.contains('Identifier "Foo"'), ast_text
	assert ast_text.contains('NewExpression'), ast_text
}

fn test_tagged_template_wrapping_retains_the_previous_expression_without_a_cycle() {
	for text in ['class Foo extends Bar`hello` {}', 'const value = first`x``y`;'] {
		parsed := parse_source(text, .script)
		assert !parsed.has_errors(), '${parsed.diagnostics}'
		ast_text := parsed.dump_ast()!
		assert ast_text.contains('TaggedTemplateLiteral'), ast_text
		assert ast_text.contains('Identifier'), ast_text
	}
}

fn test_literal_payloads_keep_their_own_data_after_parser_frames_are_reused() {
	parsed := parse_source('const re=/persistent/g;const t=tag`first\${42}last`;class C{#key;read(){return this.#key}}', .script)
	assert !parsed.has_errors()
	before := parsed.dump_ast()!
	for _ in 0 .. 30 {
		assert !parse_source('const re=/noise/i;const t=tag`other\${1}tail`;class D{#noise;read(){return this.#noise}}', .script).has_errors()
	}
	after := parsed.dump_ast()!
	assert after == before
	assert after.contains('persistent') && after.contains('first') && after.contains('#key')
	assert !after.contains('noise')
}

fn test_retained_regexp_literal_can_compile_after_its_defining_call_returns() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function make(){return ()=>/persistent/g.test("persistent")};make()', vm.realm(), 'retained-literal.js', unsafe { nil })!
	function := vm.run(mut script)!
	for _ in 0 .. 30 { assert !parse_source('(()=>/noise/i.test(`other`))()', .script).has_errors() }
	assert call(mut vm, function, js_undefined(), [])!.as_bool()
}

fn test_delayed_function_keeps_statement_and_expression_payloads() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := 'function make() {
		return function(positive) {
			var total = 0;
			if (positive) {
				for (const pair of [[2, 3], [4, 5]]) {
					var a, b;
					[a, b] = pair;
					total += a * b;
				}
			} else {
				try { throw "retained"; }
				catch (message) { return message; }
			}
			return ({total: total}).total;
		};
	}
	make()'
	mut script := Script.parse(source, vm.realm(), 'retained-payloads.js', unsafe { nil })!
	function := vm.run(mut script)!
	for _ in 0 .. 16 {
		assert !parse_source('function noise(){for(let i=0;i<4;i++){};return [77]}', .script).has_errors()
	}
	assert call(mut vm, function, js_undefined(), [Value.from_bool(true)])!.as_double() == 26
	assert call(mut vm, function, js_undefined(), [Value.from_bool(false)])!.as_string().str() == 'retained'
}

fn test_delayed_function_keeps_parameter_and_binding_initializers() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function make(){return function(call=()=>40){var value=call();let [extra=2]=[];return value+extra}};make()',
		vm.realm(), 'retained-initializers.js', unsafe { nil })!
	function := vm.run(mut script)!
	for _ in 0 .. 16 {
		assert !parse_source('function noise(a=1){var local=3;return a+local}', .script).has_errors()
	}
	assert call(mut vm, function, js_undefined(), [])!.as_double() == 42
}
