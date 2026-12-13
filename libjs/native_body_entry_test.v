module libjs

import os

const native_body_entry_source = '
var calls = 0;
function add(a, b) { calls++; return a + b; }
function strictThis() { "use strict"; return this; }
function sloppyThis() { return typeof this; }
function thrower(x) { if (x > 2) throw new Error("boom " + x); return x; }
function fact(n) { return n <= 1 ? 1 : n * fact(n - 1); }
globalThis.sum = function(n) { var s = 0; for (var i = 0; i < n; i++) s = add(s, i); return s; };
globalThis.thisKinds = function() { return String(strictThis()) + "," + sloppyThis(); };
globalThis.catches = function() {
	var out = [];
	for (var i = 0; i < 5; i++) { try { out.push(thrower(i)); } catch (e) { out.push(e.message); } }
	return out.join("|");
};
globalThis.recursive = function() { return fact(10); };
'

fn native_body_entry_run(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'native-body-entry.js', unsafe { nil })!
	return vm.run(mut script)
}

fn native_body_entry_vm() &VM {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true) or { panic(err) }
	vm.profile_native_code() or { panic(err) }
	native_body_entry_run(mut vm, native_body_entry_source) or { panic(err) }
	for call in ['sum(3)', 'thisKinds()', 'catches()', 'recursive()'] {
		native_body_entry_run(mut vm, call) or { panic(err) }
	}
	cache := os.join_path(os.temp_dir(), 'vox-native-body-entry-${os.getpid()}')
	os.rmdir_all(cache) or {}
	vm.compile_native_code(cache, '/usr/bin/clang', 1) or { panic(err) }
	vm.use_native_code(true) or { panic(err) }
	return vm
}

fn native_body_entry_results(mut vm VM) []string {
	return ['sum(100)', 'thisKinds()', 'catches()', 'recursive()', 'calls'].map(native_body_entry_run(mut vm,
		it) or { panic(err) }.str())
}

fn test_nested_compiled_bodies_enter_directly_with_unchanged_results() {
	$if !macos { return }
	mut vm := native_body_entry_vm()
	direct_native_body_entries_for_test = 0
	first := native_body_entry_results(mut vm)
	assert first[0] == '4950'
	assert first[1] == '"undefined,object"'
	assert first[2] == '"0|1|2|boom 3|boom 4"'
	assert first[3] == '3628800'
	// The first nested call of each body memoizes its entry; later ones enter directly.
	assert direct_native_body_entries_for_test > 100
	assert vm.execution_context_stack().len == 1
	assert vm.interpreter_stack().depth() == 0
	// The interpreter path computes the same results.
	vm.use_native_code(false)!
	direct_native_body_entries_for_test = 0
	interpreted := native_body_entry_results(mut vm)
	assert direct_native_body_entries_for_test == 0
	assert interpreted[..4] == first[..4]
	assert first[4] == '103'
	assert interpreted[4] == '203'
	vm.use_native_code(true)!
	again := native_body_entry_results(mut vm)
	assert direct_native_body_entries_for_test > 100
	assert again[..4] == first[..4]
}

fn test_direct_body_entry_requires_the_current_ownership_token_and_tier_state() {
	$if !macos { return }
	mut vm := native_body_entry_vm()
	native_body_entry_results(mut vm)
	mut tier := vm.native_tier or { panic('tier') }
	mut executable := unsafe { &Executable(nil) }
	for candidate in tier.observed {
		if candidate.name.str() == 'add' { executable = candidate }
	}
	assert executable != unsafe { nil }
	assert tier.memoized_native_entry(executable) != unsafe { nil }
	// Any tier change renews the epoch and drops every memo.
	tier.renew_memo_epoch()
	assert tier.memoized_native_entry(executable) == unsafe { nil }
	native_body_entry_results(mut vm)
	assert tier.memoized_native_entry(executable) != unsafe { nil }
	// A new ownership token no longer vouches for bodies validated under the old one.
	vm.use_immutable_compiler_executables(false)!
	direct_native_body_entries_for_test = 0
	assert native_body_entry_results(mut vm)[0] == '4950'
	assert direct_native_body_entries_for_test == 0
	vm.use_immutable_compiler_executables(true)!
	assert native_body_entry_results(mut vm)[0] == '4950'
	assert direct_native_body_entries_for_test == 0
	assert !vm.memo_still_vouched(executable, 2)
}
