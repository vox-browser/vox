module libjs

import os

fn direct_string_builtins_run(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'direct-string-builtins.js', unsafe { nil })!
	return vm.run(mut script)
}

const direct_string_builtins_source = '
var s = "aé\\ud83d\\ude00z";
var out = [];
for (var i = -1; i <= s.length; i++) out.push(s.charCodeAt(i));
out.push(s.charCodeAt(1.5), s.charCodeAt("2"), s.charCodeAt(), new String("q").charCodeAt(0));
out.push(String.fromCharCode(65), String.fromCharCode(-1).charCodeAt(0), String.fromCharCode(65601).charCodeAt(0));
out.push(String.fromCharCode(66.9), String.fromCharCode("67"), String.fromCharCode(68, 69));
var borrowed = { f: String.prototype.charCodeAt };
out.push(borrowed.f.call("xyz", 1));
try { String.prototype.charCodeAt.call(null, 0); out.push("no error"); } catch (e) { out.push(e.name); }
var original = String.prototype.charCodeAt;
String.prototype.charCodeAt = function(i) { return "patched" + i; };
out.push("abc".charCodeAt(0));
String.prototype.charCodeAt = original;
out.join(",")
'

// The direct paths and the native functions produce the same results,
// including out-of-range indices, conversions they leave to the native
// function, and a replaced String.prototype.charCodeAt.
fn test_direct_string_builtins_match_the_native_functions() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	direct_string_builtin_calls_for_test = 0
	direct := direct_string_builtins_run(mut vm, direct_string_builtins_source)!.str()
	assert direct == '"NaN,97,233,55357,56832,122,NaN,233,55357,97,113,A,65535,65,B,C,DE,121,TypeError,patched0"', direct
	if os.getenv('VOX_LIBJS_DIRECT_STRING_BUILTINS') != '0' {
		assert direct_string_builtin_calls_for_test > 8
	}
}
