module libjs

import os
import rand

const native_for_in_source = 'var cases=[
function(){var o={b:1,a:2,1:3,0:4};var r=[];for(var k in o)r.push(k);return r.join()},
function(){var p=Object.create({inh:1,a:9});p.a=1;p.b=2;Object.defineProperty(p,"h",{value:3,enumerable:false});var r=[];for(var k in p){r.push(k);if(k==="a")delete p.b}return r.join()},
function(){var o={x:1};var r=[];for(var k in o){r.push(k);o.y=2}return r.join()},
function(){var r=[];for(var k in "ab")r.push(k);for(var k in null)r.push(k);for(var k in undefined)r.push(k);for(var k in 5)r.push(k);return r.join()},
function(){var a=[5,6];a.x=1;var r=[];for(var k in a)r.push(k+typeof k);return r.join()},
function(){var o={$$css:true,color:"x1",display:"x2"};var s="";for(var k in o){if(k==="$$css")continue;s+=o[k]}return s},
function(){var o={a:1,b:2,c:3};var r=[];for(var k in o){if(k==="b")break;r.push(k)}return r.join()},
function(){var o={a:1};try{for(var k in o){throw k}}catch(e){return "caught "+e}return "none"},
];function all(){return cases.map(function(f){return f()}).join("|")}all();'

fn native_for_in_results(native bool) !string {
	cache := os.join_path(os.temp_dir(), 'vox-native-for-in-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	if native { vm.profile_native_code()! }
	mut define := Script.parse(native_for_in_source, vm.realm(), 'native-for-in.js', unsafe { nil })!
	vm.run(mut define)!
	if native {
		vm.compile_native_code(cache, '/usr/bin/clang', 1)!
		vm.use_native_code(true)!
	}
	mut script := Script.parse('all()', vm.realm(), 'native-for-in-run.js', unsafe { nil })!
	result := vm.run(mut script)!.to_primitive_string(mut vm)!.str()
	if native { vm.close_native_code() or {} }
	return result
}

// Natively compiled for-in steps, including their dedicated slow-step
// handler, give the interpreter's keys, order, deletion, break and throw
// behavior.
fn test_native_for_in_matches_the_interpreter() {
	if !native_bulk_functions_enabled { return }
	interpreted := native_for_in_results(false)!
	native := native_for_in_results(true)!
	assert native == interpreted
	assert interpreted == '0,1,b,a|a,inh|x|0,1|0string,1string,xstring|x1x2|a|caught a', interpreted
}
