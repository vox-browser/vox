// SPDX-License-Identifier: BSD-2-Clause
// Semantic regression corpus: each case is an expression evaluated through the
// real VM (wrapped in String(...)), compared with the value the specification
// requires. It complements the AST corpus, which checks syntax only, and gives
// later optimizer work a broad correctness net.
module libjs

struct SemanticCase {
	source   string
	expected string
}

const semantic_cases = [
	SemanticCase{'1 + 2', '3'},
	SemanticCase{'"a" + "b"', 'ab'},
	SemanticCase{'[1,2,3].length', '3'},
	SemanticCase{'(() => { var a=[1,2]; a.push(3); return a.join() })()', '1,2,3'},
	SemanticCase{'[1,2,3].map(x => x * 2).join()', '2,4,6'},
	SemanticCase{'[1,2,3].filter(x => x > 1).join()', '2,3'},
	SemanticCase{'[1,2,3].reduce((a, b) => a + b, 0)', '6'},
	SemanticCase{'(() => { var o = {a: 1}; return o.a })()', '1'},
	SemanticCase{'(() => { var o = {}; o.x = 1; return o.x })()', '1'},
	SemanticCase{'(() => { var o = {a: 1}; delete o.a; return o.a === undefined })()', 'true'},
	SemanticCase{'(() => { var o = {}; Object.defineProperty(o, "x", {value: 5, writable: false, enumerable: false, configurable: false}); return o.x + "|" + Object.keys(o).length })()', '5|0'},
	SemanticCase{'[1,[2,[3]]].flat(2).join()', '1,2,3'},
	SemanticCase{'[3,1,2].sort().join()', '1,2,3'},
	SemanticCase{'"abc".charCodeAt(1)', '98'},
	SemanticCase{'"a,b,c".split(",").length', '3'},
	SemanticCase{'"Hello".toLowerCase()', 'hello'},
	SemanticCase{'(() => { var x = 10; function f() { return x + 1 } return f() })()', '11'},
	SemanticCase{'((a) => a * 2)(21)', '42'},
	SemanticCase{'(() => { class A { constructor(x) { this.x = x } get y() { return this.x + 1 } } return new A(1).y })()', '2'},
	SemanticCase{'(() => { class A { static s() { return 9 } } return A.s() })()', '9'},
	SemanticCase{'(() => { var o = { get x() { return 42 } }; return o.x })()', '42'},
	SemanticCase{'(() => { var o = { set x(v) { this.y = v } }; o.x = 5; return o.y })()', '5'},
	SemanticCase{'(() => { try { null.x } catch (e) { return e instanceof TypeError } })()', 'true'},
	SemanticCase{'(() => { try { throw 1 } catch (e) { return e } finally { } })()', '1'},
	SemanticCase{'typeof undefined', 'undefined'},
	SemanticCase{'typeof function(){}', 'function'},
	SemanticCase{'Array.isArray([])', 'true'},
	SemanticCase{'(() => { var a = [1,2,3]; a.splice(1,1); return a.join() })()', '1,3'},
	SemanticCase{'[1,2,3].slice(1).join()', '2,3'},
	SemanticCase{'JSON.parse(JSON.stringify([1,{a:"b"}]))[1].a', 'b'},
	SemanticCase{'(() => { var m = new Map(); m.set("a", 1); return m.get("a") })()', '1'},
	SemanticCase{'new Set([1,2,2]).size', '2'},
	SemanticCase{'(() => { var a = [1,2]; return [...a, 3].join() })()', '1,2,3'},
	SemanticCase{'Object.keys({a:1, b:2}).join()', 'a,b'},
	SemanticCase{'(() => { function* g() { yield 1; yield 2 } return [...g()].join() })()', '1,2'},
	SemanticCase{'/(\\d+)-(\\d+)/.exec("10-20")[2]', '20'},
	SemanticCase{'(() => { var a = [1,2,3]; a.length = 1; return a.join() })()', '1'},
	SemanticCase{'Object.create({p:1}).p', '1'},
	SemanticCase{'(() => { var a = []; a[2] = 1; return a.length })()', '3'},
	SemanticCase{'(() => { var x = 0; for (var i = 0; i < 3; i++) x += i; return x })()', '3'},
	SemanticCase{'(() => { switch (2) { case 1: return "a"; case 2: return "b"; default: return "c" } })()', 'b'},
	SemanticCase{'[1,2,3].includes(2)', 'true'},
	SemanticCase{'[1,2,3].indexOf(2)', '1'},
	SemanticCase{'"abc".slice(1)', 'bc'},
	SemanticCase{'Number("42") + 1', '43'},
	SemanticCase{'String(42) + "x"', '42x'},
	SemanticCase{'0.1 + 0.2', '0.30000000000000004'},
	SemanticCase{'Math.max(1, 5, 3)', '5'},
	SemanticCase{'"a" in {a:1}', 'true'},
	SemanticCase{'(() => { var f = function named() { return named.name }; return f() })()', 'named'},
	SemanticCase{'(() => { var a = [1,2,3]; a.reverse(); return a.join() })()', '3,2,1'},
	SemanticCase{'[..."ab"].join()', 'a,b'},
	SemanticCase{'(() => { var a = [1,2,3]; return a.find(x => x > 1) })()', '2'},
	SemanticCase{'(() => { var a = [1,2,3]; return a.every(x => x > 0) })()', 'true'},
	SemanticCase{'(() => { var a = [1,2,3]; return a.some(x => x > 2) })()', 'true'},
	SemanticCase{'(() => { var o = {}; o[Symbol.iterator] = 1; return typeof o[Symbol.iterator] })()', 'number'},
	SemanticCase{'(() => { var s = ""; for (var i = 0; i < 5; i++) s += i; return s })()', '01234'},
	SemanticCase{'(() => { var s = ""; var i = 0; while (i < 5) { s += i; i++ } return s })()', '01234'},
	SemanticCase{'(() => { var s = ""; var i = 0; do { s += i; i++ } while (i < 5); return s })()', '01234'},
	SemanticCase{'(() => { var s = ""; for (var i = 5; i > 0; i--) s += i; return s })()', '54321'},
	SemanticCase{'(() => { var s = ""; for (var i = 0; i < 3; i++) for (var j = 0; j < 2; j++) s += i + "" + j; return s })()', '000110112021'},
	SemanticCase{'(() => { var x = 0; for (var i = 0; i < 10; i++) { if (i < 5) x += i; else x += 10 } return x })()', '60'},
	SemanticCase{'(() => { var s = ""; for (var i = 0; i < 4; i++) { if (i < 2) continue; s += i } return s })()', '23'},
	SemanticCase{'(() => { var s = ""; for (var i = 0; i < 5; i++) { if (i == 3) break; s += i } return s })()', '012'},
	SemanticCase{'(() => { var s = ""; for (var k in {a:1,b:2}) s += k; return s })()', 'ab'},
	SemanticCase{'(() => { var s = ""; var i = 0; while (true) { if (i >= 3) break; s += i; i++ } return s })()', '012'},
	SemanticCase{'(() => { var n = 0; for (var i = 0; i < 3; i++) n += i < 2 ? 1 : 10; return n })()', '12'},
	SemanticCase{'(() => { var a = ["b","a","c"]; var s = ""; for (var i = 0; i < a.length; i++) if (a[i] < "b") s += a[i]; return s })()', 'a'},
	SemanticCase{'(() => { var r = 0; for (var i = 0; i < 100; i++) r += i; return r })()', '4950'},
]

fn semantic_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('String(' + source + ')', vm.realm(), 'semantic-corpus.js', unsafe { nil })!
	result := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 10_000_000 })!
	return result.as_string().str()
}

fn test_semantic_corpus() {
	mut failures := []string{}
	for index, case in semantic_cases {
		actual := semantic_eval(case.source) or { 'ERROR: ' + err.msg() }
		if actual != case.expected {
			failures << '#${index} ${case.source}: expected ${case.expected}, got ${actual}'
		}
	}
	assert failures.len == 0, failures.join('\n')
}
