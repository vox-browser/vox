module libjs

import os
import rand

fn native_binding_test_cache(prefix string) string {
	temporary := os.getenv_opt('TMPDIR') or { os.temp_dir() }
	return os.join_path(temporary, prefix + rand.uuid_v4())
}

fn native_binding_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'native-binding.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })
}

fn test_bulk_binding_and_value_steps_reuse_compiled_code_and_keep_fallbacks() {
	directory := native_binding_test_cache('vox-bulk-binding-')
	defer { os.rmdir_all(directory) or {} }
	source := 'globalThis.answer=41;
		function receiver(){"use strict";return this===undefined}
		function choose(value){if(value) return answer; return receiver()?0:-1}
		function repeated(){return answer+answer+answer+answer+answer+answer+answer+answer}
		function invert(value){return !value}
		function add(left,right){return left+right}
		function missing(){try { return unboundName?1:2 } catch(e) { return e instanceof ReferenceError }}
		choose("")===0&&choose("x")===41&&choose(0n)===0&&choose(1n)===41&&repeated()===328&&missing()&&
		invert(false)&&!invert(1n)&&add(1,2)===3&&Object.is(add(-0,-0),-0)&&
		Number.isNaN(add(Infinity,-Infinity))&&add("a","b")==="ab"&&add(1n,2n)===3n&&
		add("x",{valueOf(){return 2}})==="x2"'
	for visit in 0 .. 2 {
		mut vm := VM.create()
		vm.use_immutable_compiler_executables(true)!
		create_simple_execution_context(mut vm)
		compiler := if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }
		vm.enable_native_code_cache(directory, compiler)!
		vm.diagnose_native_code(true)!
		assert native_binding_eval(mut vm, source)!.as_bool()
		if visit == 0 {
			mut tier := vm.native_tier?
			mut cache := tier.persistent?
			keys, selected := cache.select_batch(vm)!
			generated, _ := native_source(selected, true)!
			assert generated.contains('goto planned;')
			assert generated.contains('if(binding_step(state,row+1,')
			assert generated.contains('branch=branch_truth(')
			assert generated.contains('if(!add_number_pair(v,')
			build := prepare_native_library(selected, cache.directory, compiler, true)!
			compiled := build.compile_and_publish(cache.directory, cache.abi, keys)!
			cache.install_batch(mut tier, keys, compiled)!
			assert native_binding_eval(mut vm, source)!.as_bool()
		} else {
			stats := vm.native_code_cache_stats()
			assert stats.cache_hits >= 4 && stats.compiler_invocations == 0
		}
		assert native_binding_eval(mut vm, 'var reads=0; Object.defineProperty(globalThis,"answer",{
			get(){reads++; return 42},configurable:true}); choose(true)===42&&reads===1&&repeated()===336&&reads===9')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert activity.entries >= 5 && activity.fast_steps > 0 && activity.slow_steps > 0
		assert activity.native_binding_steps > 0
		assert activity.native_owned_binding_steps == if recheck_binding_plans || checked_interpreter_operands {
			u64(0)
		} else {
			activity.native_binding_steps
		}
		vm.close_native_code()!
	}
}

fn test_owned_binding_read_rejects_exposed_or_replaced_frame_values() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut environment := DeclarativeEnvironment.create(none)
	name := utf16_string('binding')
	environment.create_mutable_binding(mut vm, name, false)!
	environment.initialize_binding(mut vm, name, Value.from_i32(42), .normal)!
	mut frame := ExecutionContext.create(8, []Value{}, 0)
	frame.lexical_environment = Environment(environment)
	vm.push_execution_context(mut frame)
	defer { vm.pop_execution_context() }
	instruction := Instruction{op: .get_binding, dst: Operand.register(5), target: static_binding_scope}
	executable := &Executable{registers_and_locals_count: 8, identifier_table: [name],
		instructions: [instruction], bytecode_length: 1}
	executable.validate(0)!
	plan := native_binding_plan(instruction, executable, 0)?
	invocation := NativeInvocation{vm: &vm, executable: executable}
	mut value := js_undefined()
	assert native_owned_binding_read(&invocation, &plan[0], frame.values.data, &value) == 1
	assert value.as_i32() == 42
	previous_values := frame.values.data
	frame.values = frame.values.clone()
	value = js_undefined()
	assert native_owned_binding_read(&invocation, &plan[0], previous_values, &value) == 0
	assert value.is_undefined()
	frame.exposed = true
	assert native_owned_binding_read(&invocation, &plan[0], frame.values.data, &value) == 0
	assert value.is_undefined()
}

fn test_native_binding_reads_keep_live_scopes_receivers_and_lookup_hooks() {
	defer { set_native_binding_reads_for_testing(true) }
	cache := native_binding_test_cache('vox-native-binding-')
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
	cache := native_binding_test_cache('vox-native-binding-budget-')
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
	cache := native_binding_test_cache('vox-native-binding-owner-')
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
	cache := native_binding_test_cache('vox-native-binding-hints-')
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
	assert vm.native_binding_value(&name, &coordinate, Environment(inner)).as_i32() == 11
	assert coordinate == u32(1) << 24
	outer.set_mutable_binding_direct(mut vm, 0, Value.from_i32(13), true)!
	assert vm.native_binding_value(&name, &coordinate, Environment(inner)).as_i32() == 13
	outer.set_mutable_binding_direct(mut vm, 0, js_undefined(), true)!
	assert vm.native_binding_value(&name, &coordinate, Environment(inner)).is_undefined()
	unrelated := utf16_string('unrelated')
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), coordinate, &unrelated) == unsafe { nil }
	object := Object.create(vm.realm(), none)
	with_scope := ObjectEnvironment.create(object, true, Environment(outer))
	assert vm.hinted_binding_slot[NativeInvocation](Environment(with_scope), coordinate, &name) == unsafe { nil }
	assert outer.delete_binding(mut vm, name)!
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), coordinate, &name) == unsafe { nil }
	assert vm.native_binding_value(&name, &coordinate, Environment(inner)).is_special_empty_value()
}

fn test_native_one_hop_binding_tracks_the_live_function_outer() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	name := utf16_string('captured')
	mut first := DeclarativeEnvironment.create(none)
	mut second := DeclarativeEnvironment.create(none)
	for index, outer in [first, second] {
		mut record := unsafe { &DeclarativeEnvironment(outer) }
		record.create_mutable_binding(mut vm, name, true)!
		record.initialize_binding(mut vm, name, Value.from_i32(i32(index + 1)), .normal)!
	}
	mut inner := FunctionEnvironment.create(Environment(first))
	coordinate := u32(1) << 24
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), coordinate, &name).value.as_i32() == 1
	inner.outer = Environment(second)
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), coordinate, &name).value.as_i32() == 2
	block := DeclarativeEnvironment.create(Environment(inner))
	assert vm.hinted_binding_slot[NativeInvocation](Environment(block), u32(2) << 24, &name).value.as_i32() == 2
	activity := vm.diagnose_native_code(false)!
	assert activity.native_direct_binding_hops == u64(if direct_binding_hop { 2 } else { 0 })
	inner.outer = none
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), coordinate, &name) == unsafe { nil }
}

fn test_hinted_binding_walk_checks_each_live_scope_before_reading_the_slot() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	name := utf16_string('value')
	mut outer := DeclarativeEnvironment.create(none)
	outer.create_mutable_binding(mut vm, name, false)!
	outer.initialize_binding(mut vm, name, Value.from_i32(7), .normal)!
	activation := FunctionEnvironment.create(Environment(outer))
	mut block := DeclarativeEnvironment.create(Environment(activation))
	coordinate := u32(2) << 24
	assert vm.hinted_binding_slot[ExecutionContext](Environment(block), coordinate, &name).value.as_i32() == 7
	assert vm.hinted_binding_slot[NativeInvocation](Environment(block), coordinate, &name).value.as_i32() == 7

	// Replacing the middle scope with a lookup hook invalidates the hint.
	object := Object.create(vm.realm(), none)
	with_scope := ObjectEnvironment.create(object, true, Environment(outer))
	block.outer = Environment(with_scope)
	assert vm.hinted_binding_slot[ExecutionContext](Environment(block), coordinate, &name) == unsafe { nil }
	assert vm.hinted_binding_slot[NativeInvocation](Environment(block), coordinate, &name) == unsafe { nil }
	block.outer = none
	assert vm.hinted_binding_slot[ExecutionContext](Environment(block), coordinate, &name) == unsafe { nil }
	assert vm.hinted_binding_slot[NativeInvocation](Environment(block), coordinate, &name) == unsafe { nil }
}

fn test_native_declarative_scope_projects_the_live_concrete_record() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	name := utf16_string('live')
	mut declarative := DeclarativeEnvironment.create(none)
	mut function := FunctionEnvironment.create(Environment(declarative))
	declarative.create_mutable_binding(mut vm, name, true)!
	function.create_mutable_binding(mut vm, name, true)!
	declarative.initialize_binding(mut vm, name, Value.from_i32(7), .normal)!
	function.initialize_binding(mut vm, name, Value.from_i32(11), .normal)!
	declaration := native_declarative_binding_environment(Environment(declarative))
	activation := native_declarative_binding_environment(Environment(function))
	assert voidptr(declaration) == voidptr(declarative)
	assert voidptr(activation) == voidptr(&function.DeclarativeEnvironment)
	assert declaration.hinted_binding(0, &name).value.as_i32() == 7
	function.set_mutable_binding_direct(mut vm, 0, Value.from_i32(13), true)!
	assert activation.hinted_binding(0, &name).value.as_i32() == 13
	object := Object.create(vm.realm(), none)
	with_scope := ObjectEnvironment.create(object, true, Environment(function))
	assert native_declarative_binding_environment(Environment(with_scope)) == unsafe { nil }
}

fn test_native_hinted_binding_reads_the_current_module_record() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	name := utf16_string('local')
	mut first := ModuleEnvironment.create(vm.realm())
	mut second := ModuleEnvironment.create(vm.realm())
	first.create_mutable_binding(mut vm, name, true)!
	first.initialize_binding(mut vm, name, Value.from_i32(11), .normal)!
	second.create_mutable_binding(mut vm, name, true)!
	second.initialize_binding(mut vm, name, Value.from_i32(13), .normal)!
	mut inner := FunctionEnvironment.create(Environment(first))
	mut hint := no_binding_hint
	assert vm.native_binding_value(&name, &hint, Environment(inner)).as_i32() == 11
	assert hint == u32(1) << 24
	inner.outer = Environment(second)
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), hint, &name).value.as_i32() == 13
	assert second.delete_binding(mut vm, name)!
	assert vm.hinted_binding_slot[NativeInvocation](Environment(inner), hint, &name) == unsafe { nil }
}
