module libjs

fn test_duplicate_formal_parameter_checks_preserve_context_and_order() {
	for item in [
		['(a,a)=>a', 'not allowed in arrow function'],
		['function f(a,a) {"use strict";}', 'not allowed in strict mode'],
		['function f(a,a=1) {}', 'not allowed'],
		['class F { method(a,b,c,d,e,f,g,h,i,a) {} }', 'not allowed'],
		['({ method(a,{key:a}) {} })', 'not allowed'],
	] {
		parsed := parse_source(item[0], .script)
		assert parsed.has_errors(), item[0]
		assert parsed.diagnostics.any(it.message.contains("Duplicate parameter 'a' " + item[1]))
	}
	assert !parse_source('function f(a,a) {}', .script).has_errors()
	assert !parse_source('class F { one(a,b,c,d,e,f,g,h,i) {} two(a,b,c,d,e,f,g,h,i) {} }',
		.script).has_errors()
}
