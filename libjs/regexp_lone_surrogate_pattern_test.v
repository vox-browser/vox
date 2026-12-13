module libjs

fn regexp_lone_surrogate_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'regexp-lone-surrogate.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 1000000})
}

// KaTeX's lexer builds its token RegExp from a string holding lone
// surrogates ([\uD800-\uDBFF][\uDC00-\uDFFF], [^\uD800-\uDFFF]). Compiling
// it threw "invalid Unicode source character", so every formula failed.
fn test_string_patterns_with_lone_surrogates_compile_and_match_code_units() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert regexp_lone_surrogate_eval(mut vm, 'var pair=new RegExp("^[\\uD800-\\uDBFF][\\uDC00-\\uDFFF]$");pair.test("\\u{1F600}")&&!pair.test("ab")&&pair.source==="^[\\uD800-\\uDBFF][\\uDC00-\\uDFFF]$"')!.as_bool()
	assert regexp_lone_surrogate_eval(mut vm, 'var other=new RegExp("\\\\\\\\[^\\uD800-\\uDFFF]");other.test("\\\\a")&&!other.test("\\\\\\uD83D")')!.as_bool()
	assert regexp_lone_surrogate_eval(mut vm, 'new RegExp("\\uD83D").test("\\u{1F600}")&&!new RegExp("\\uD83D","u").test("\\u{1F600}")')!.as_bool()
}

fn test_katex_token_pattern_splits_input() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	source := 'var space="[ \\r\\n\\t]",word="\\\\\\\\[a-zA-Z@]+",symbol="\\\\\\\\[^\\uD800-\\uDFFF]",accents="[\\u0300-\\u036f]";' +
		'var token=new RegExp("("+space+"+)|([!-\\\\[\\\\]-\\u2027\\u202A-\\uD7FF\\uF900-\\uFFFF]"+accents+"*|[\\uD800-\\uDBFF][\\uDC00-\\uDFFF]"+accents+"*|"+word+"|"+symbol+")","g");' +
		'"x^2 \\\\frac{\\u00e9}{\\u{1F600}}".match(token).join("|")==="x|^|2| |\\\\frac|{|\\u00e9|}|{|\\u{1F600}|}"'
	assert regexp_lone_surrogate_eval(mut vm, source)!.as_bool()
}

fn test_non_ascii_patterns_keep_their_source_and_flags() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert regexp_lone_surrogate_eval(mut vm, 'var r=new RegExp("caf\\u00e9+","i");r.source==="caf\\u00e9+"&&r.test("CAF\\u00c9\\u00e9")')!.as_bool()
	assert regexp_lone_surrogate_eval(mut vm, '/\\u{1F600}+/u.test("\\u{1F600}\\u{1F600}")&&/[\\u00e0-\\u00ff]/.test("\\u00e9")&&/é/.test("café")')!.as_bool()
}
