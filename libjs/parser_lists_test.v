module libjs

fn test_parser_scratch_lists_keep_nested_and_empty_lists_independent() {
	mut scratch := ['outer']
	mark := scratch.len
	assert take_scratch_list(mut scratch, mark).len == 0
	for item in ['one', 'two', 'three'] {
		scratch << item
	}
	inner := take_scratch_list(mut scratch, mark)
	scratch << 'later'
	assert take_scratch_list(mut scratch, 0) == ['outer', 'later']
	assert scratch.len == 0
	assert inner == ['one', 'two', 'three']

	parsed := parse_source('
		"use strict";
		function join(...items) { return items.join(":"); }
		function outer(a = ((x, y, z) => join(x, y, z))(1, 2, 3), b = join()) {
			const first = {name: a, nested: {values: [4, [5, 6, 7], , ...[8, 9]]}, ...{last: b}};
			const second = (() => { const x = 1, y = 2, z = 3; return (x, (y, z), 10); })();
			return [first.name, first.nested.values.join("/"), first.last, second, [].length, Object.keys({}).length].join("|");
		}
		outer();
	', .script)
	assert !parsed.has_errors()
	ast := parsed.dump_ast()!
	assert ast.contains('ObjectExpression')
	assert ast.contains('SequenceExpression')
	assert ast.contains('SpreadExpression')
}
