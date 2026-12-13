module libjs

import os

const lean_binding_read_source = '
var g = 5;
var outer = 1;
let lexical = 2;
function makeCounter(start) {
	let count = start;
	return function() { count++; return count + outer + lexical; };
}
var counter = makeCounter(10);
function deep() {
	let a = 1;
	return function() { let b = 2; return function() { return a + b + outer + g; }; };
}
var deepest = deep()();
function tdz() { try { return early; } catch (e) { return e.name; } let early = 1; }
function withScope(o) { var x = 1; with (o) { return x; } }
function shadow() { var outer = 100; return function() { return outer; }; }
var shadowed = shadow();
globalThis.readAll = function(n) {
	var total = 0;
	for (var i = 0; i < n; i++) total += counter() + deepest() + shadowed() + g;
	return total + "," + tdz() + "," + withScope({x: 7}) + "," + withScope({});
};
'

fn lean_binding_read_run(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'lean-binding-read.js', unsafe { nil })!
	return vm.run(mut script)
}

fn lean_binding_read_vm(name string) &VM {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true) or { panic(err) }
	vm.profile_native_code() or { panic(err) }
	lean_binding_read_run(mut vm, lean_binding_read_source) or { panic(err) }
	lean_binding_read_run(mut vm, 'readAll(2)') or { panic(err) }
	cache := os.join_path(os.temp_dir(), 'vox-lean-binding-read-${name}-${os.getpid()}')
	os.rmdir_all(cache) or {}
	vm.compile_native_code(cache, '/usr/bin/clang', 1) or { panic(err) }
	vm.use_native_code(true) or { panic(err) }
	return vm
}

fn test_lean_binding_reads_match_the_general_lookup() {
	$if !macos { return }
	mut lean := lean_binding_read_vm('lean')
	lean_binding_reads_for_test = 0
	fast := lean_binding_read_run(mut lean, 'readAll(50)')!.str()
	assert lean_binding_reads_for_test > 200
	// The counter closure mutates its captured binding between reads.
	assert lean_binding_read_run(mut lean, 'counter()')!.str() == '66'
	// The general path: no scope hints and no global read sites.
	set_native_binding_hints_for_testing(false)
	global_read_sites_disabled_for_test = true
	defer {
		set_native_binding_hints_for_testing(true)
		global_read_sites_disabled_for_test = false
	}
	mut general := lean_binding_read_vm('general')
	lean_binding_reads_for_test = 0
	slow := lean_binding_read_run(mut general, 'readAll(50)')!.str()
	assert lean_binding_reads_for_test == 0
	assert fast == slow
	assert fast.ends_with(',"ReferenceError",7,1"') || fast.ends_with(',ReferenceError,7,1"'), fast
}
