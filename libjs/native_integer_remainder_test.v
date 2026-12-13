module libjs

import os

const native_remainder_source = '
function rem(a, b) { return a % b; }
function show(x) { return Object.is(x, -0) ? "-0" : String(x); }
globalThis.remainders = function() {
	var pairs = [[7,3],[-7,3],[7,-3],[-7,-3],[-0,3],[0,3],[0,-3],[6,3],[-6,3],[7.5,2],[7,2.5],[2147483647,2],
		[2147483647,2147483647],[4294967297,5],[-2147483648,7],[5,0],[0,0],[NaN,2],[2,NaN],[Infinity,3],[3,Infinity],[1e21,7]];
	var out = [];
	for (var round = 0; round < 3; round++)
		for (var i = 0; i < pairs.length; i++) out.push(show(rem(pairs[i][0], pairs[i][1])));
	return out.slice(0, pairs.length).join(",") + "|" + (out.join(",") == [out.slice(0, pairs.length).join(","), out.slice(0, pairs.length).join(","), out.slice(0, pairs.length).join(",")].join(","));
};
'

fn native_remainder_run(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'native-remainder.js', unsafe { nil })!
	return vm.run(mut script)
}

// Compiled % takes the integer remainder only where it equals Number::remainder;
// signs, -0, fractions, zero divisors and non-int32 values keep fmod.
fn test_compiled_remainder_matches_the_interpreter() {
	$if !macos { return }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	native_remainder_run(mut vm, native_remainder_source)!
	interpreted := native_remainder_run(mut vm, 'remainders()')!.str()
	assert interpreted == '"1,-1,1,-1,-0,0,0,0,-0,1.5,2,1,0,2,-2,NaN,NaN,NaN,NaN,NaN,3,6|true"', interpreted
	cache := os.join_path(os.temp_dir(), 'vox-native-remainder-${os.getpid()}')
	os.rmdir_all(cache) or {}
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.use_native_code(true)!
	compiled := native_remainder_run(mut vm, 'remainders()')!.str()
	assert compiled == interpreted, compiled
}
