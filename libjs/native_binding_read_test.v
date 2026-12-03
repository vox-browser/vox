module libjs

import os
import rand

fn native_binding_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'native-binding.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })
}

fn test_native_binding_reads_keep_live_scopes_receivers_and_lookup_hooks() {
	defer { set_native_binding_reads_for_testing(true) }
	cache := os.join_path(os.temp_dir(), 'vox-native-binding-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut results := [][]string{}
	for enabled in [false, true] {
		set_native_binding_reads_for_testing(enabled)
		mut vm := VM.create()
		vm.use_immutable_compiler_executables(true)!
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		native_binding_eval(mut vm, '
			globalThis.x=1;
			function read(){return x}
			function strictFn(){"use strict";return this}
			function invoke(){return strictFn()}
			function captured(x){return function(){return x}}
			function withRead(o){with(o){return x}}
			function withCall(o){with(o){return f()}}
			function tdzRead(){try{{return shadow;let shadow=1}}catch(e){return e instanceof ReferenceError}}
			function evalRead(){eval("var z=42");return z===42}
			function checkEval(){
				if(typeof eval==="function") return evalRead();
				try { evalRead(); } catch(e) { return e instanceof ReferenceError; }
				return false;
			}
			var get=captured(7);
			read();invoke();get();withRead({x:1});withCall({f(){return 1}});tdzRead();checkEval()
		')!
		vm.compile_native_code(cache, '/usr/bin/clang', 1)!
		vm.diagnose_native_code(true)!
		mut samples := []string{}
		for source in [
			'x=42;read()===42&&get()===7&&invoke()===undefined',
			'var n=0;Object.defineProperty(globalThis,"x",{configurable:true,get(){n++;return 8}});read()===8&&n===1',
			'var n=0,o={get x(){n++;return 9}};withRead(o)===9&&n===1',
			'var n=0,p=new Proxy({x:9},{has(t,k){if(k==="x")n++;return Reflect.has(t,k)}});withRead(p)===9&&n===2',
			'tdzRead()',
			'checkEval()',
			'var o={f(){return this}};withCall(o)===o',
			'var o={x:1};o[Symbol.unscopables]={x:true};withRead(o)===8',
			'let x=(()=>{try{read()}catch(e){return e instanceof ReferenceError?81:0}})();read()===81',
		] { samples << native_binding_eval(mut vm, source)!.str() }
		activity := vm.diagnose_native_code(false)!
		assert (activity.native_binding_steps > 0) == enabled
		assert (activity.native_global_binding_steps > 0) == enabled
		for sample in samples { assert sample == 'true' }
		results << samples
		vm.close_native_code()!
	}
	assert results[0] == results[1]
}

fn test_native_binding_reads_preserve_exact_instruction_budgets() {
	defer { set_native_binding_reads_for_testing(true) }
	cache := os.join_path(os.temp_dir(), 'vox-native-binding-budget-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut results := [][]string{}
	for mode in 0 .. 3 {
		set_native_binding_reads_for_testing(mode == 2)
		mut vm := VM.create()
		vm.use_immutable_compiler_executables(true)!
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut script := Script.parse('function make(x){return function read(){return x}}var read=make(42);function invoke(){try{return read()}finally{}}invoke()', vm.realm(), 'native-binding-budget.js', unsafe { nil })!
		assert vm.run(mut script)!.as_double() == 42
		vm.compile_native_code(cache, '/usr/bin/clang', 1)!
		vm.use_native_code(mode != 0)!
		mut samples := []string{}
		for budget in 1 .. 100 {
			if value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: u64(budget) }) {
				samples << value.str()
			} else {
				assert is_throw_completion(err)
				samples << thrown_value(err).as_object().error_message() or { '' }
			}
		}
		results << samples
		vm.close_native_code()!
	}
	assert results[0] == results[1] && results[1] == results[2]
}

fn test_compiled_binding_read_requires_the_current_validation_owner() {
	cache := os.join_path(os.temp_dir(), 'vox-native-binding-owner-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	vm.use_immutable_compiler_executables(true)!
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert native_binding_eval(mut vm, 'var x=41;function read(){return x}read()')!.as_double() == 41
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.diagnose_native_code(true)!
	assert native_binding_eval(mut vm, 'x=42;read()')!.as_double() == 42
	assert vm.diagnose_native_code(false)!.native_binding_steps > 0

	vm.use_immutable_compiler_executables(false)!
	vm.use_immutable_compiler_executables(true)!
	vm.diagnose_native_code(true)!
	assert native_binding_eval(mut vm, 'x=43;read()')!.as_double() == 43
	activity := vm.diagnose_native_code(false)!
	assert activity.entries > 0 && activity.native_binding_steps == 0
	assert activity.native_global_binding_steps == 0
}

fn test_native_binding_hints_reuse_coordinates_across_live_closures() {
	cache := os.join_path(os.temp_dir(), 'vox-native-binding-hints-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	defer { set_native_binding_hints_for_testing(true) }
	mut vm := VM.create()
	vm.use_immutable_compiler_executables(true)!
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	native_binding_eval(mut vm, '
		function make(value) {
			const relay = () => value;
			return { read() { return relay(); }, set(v) { value = v; } };
		}
		var a = make(3), b = make(11);
		a.read(); b.read(); a.set(4);
	')!
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for enabled in [false, true] {
		set_native_binding_hints_for_testing(enabled)
		vm.diagnose_native_code(true)!
		ok := native_binding_eval(mut vm, '
			a.set(4); b.set(11);
			var initial = a.read() === 4 && b.read() === 11;
			a.set(19);
			initial && b.read() === 11 && a.read() === 19 && a.read() === 19
		')!
		assert ok.to_boolean()
		activity := vm.diagnose_native_code(false)!
		assert activity.native_binding_steps > 0
		assert (activity.native_binding_hint_hits > 0) == enabled
	}
}

fn test_native_binding_hint_validates_names_deleted_slots_and_environment_kind() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	name := utf16_string('captured')
	mut outer := DeclarativeEnvironment.create(none)
	outer.create_mutable_binding(mut vm, name, true)!
	outer.initialize_binding(mut vm, name, Value.from_i32(11), .normal)!
	inner := DeclarativeEnvironment.create(Environment(outer))
	mut coordinate := no_binding_hint
	assert (vm.native_binding_value(&name, &coordinate, Environment(inner)) or { panic('first read') }).as_i32() == 11
	assert coordinate == u32(1) << 24
	outer.set_mutable_binding_direct(mut vm, 0, Value.from_i32(13), true)!
	assert (vm.native_binding_value(&name, &coordinate, Environment(inner)) or { panic('live read') }).as_i32() == 13
	unrelated := utf16_string('unrelated')
	assert vm.native_hinted_binding(Environment(inner), coordinate, &unrelated) == unsafe { nil }
	object := Object.create(vm.realm(), none)
	with_scope := ObjectEnvironment.create(object, true, Environment(outer))
	assert vm.native_hinted_binding(Environment(with_scope), coordinate, &name) == unsafe { nil }
	assert outer.delete_binding(mut vm, name)!
	assert vm.native_hinted_binding(Environment(inner), coordinate, &name) == unsafe { nil }
}
