module libjs

import os
import rand

fn test_native_tagged_integer_addition_preserves_number_and_fallback_results() {
	for bulk in [false, true] {
		native_bulk_functions_for_test = bulk
		defer { native_bulk_functions_for_test = false }
		directory := os.join_path(os.temp_dir(), 'vox-native-tagged-add-' + rand.uuid_v4())
		defer { os.rmdir_all(directory) or {} }
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		defer { vm.close_native_code() or {} }
		mut setup := Script.parse('
			function pair(a, b) { return a + b; }
			function repeated(a, b) {
				let x = a;
				for (let i = 0; i < 3; i++) x = x + b;
				return x;
			}
			pair(1, 3); repeated(7, 5);
		', vm.realm(), 'native-tagged-add.js', unsafe { nil })!
		vm.run(mut setup)!
		mut tier := vm.native_tier or { panic('Missing native tier') }
		selected := tier.observed
		build := prepare_native_library(selected, directory, '/usr/bin/clang', bulk)!
		compiled := build.load(build.compile()!)!
		tier.handle = compiled.handle
		tier.profiling = false
		for index, executable in selected { tier.set_native_entry(executable, compiled.entries[index]) }
		vm.use_native_code(true)!
		mut checks := Script.parse('
			let state = "";
			let left = {valueOf(){state += "a"; return 5;}};
			let right = {valueOf(){state += "b"; return 6;}};
			pair(-8, 3) === -5 && pair(2147483647, 1) === 2147483648 &&
			pair(-2147483648, -1) === -2147483649 && pair(2147483647, 2147483647) === 4294967294 &&
			Object.is(pair(-0, -0), -0) && Object.is(pair(-0, 0), 0) &&
			pair(1, 0.5) === 1.5 && Number.isNaN(pair(NaN, 1)) &&
			pair(Infinity, 2) === Infinity && pair(2n, 3n) === 5n && pair("a", 2) === "a2" &&
			pair(left, right) === 11 && state === "ab" && repeated(7, 5) === 22;
		', vm.realm(), 'native-tagged-add-check.js', unsafe { nil })!
		vm.diagnose_native_code(true)!
		assert vm.run_with_limits(mut checks, ExecutionLimits{max_instructions: 10000})!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert activity.entries == 13
		assert activity.native_tagged_integer_additions == if native_tagged_integer_addition { u64(7) } else { u64(0) }
	}
}

fn test_native_primitive_operations_preserve_strings_identity_coercion_and_truthiness() {
	defer { set_native_primitive_ops_for_testing(true) }
	mut fast_counts := []u64{}
	mut slow_counts := []u64{}
	for enabled in [false, true] {
		set_native_primitive_ops_for_testing(enabled)
		cache := os.join_path(os.temp_dir(), 'vox-native-primitives-' + rand.uuid_v4())
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut setup := Script.parse('function eq(a,b){return a==b}function ne(a,b){return a!=b}function same(a,b){return a===b}function diff(a,b){return a!==b}function type(a){return typeof a}function truth(a){if(a)return !a;return !a}function coalesce(a,b){return a??b}
		function isNullish(a){return null==a}function notNullish(a){return a!=null}
		function shadow(a,undefined){return a==undefined}
		type(1);eq(1,1);ne(1,1);same(1,1);diff(1,1);truth(1);coalesce(1,2);isNullish(1);notNullish(1);shadow(1,1)', vm.realm(), 'native-primitives.js', unsafe { nil })!
		vm.run(mut setup)!
		vm.compile_native_code(cache, '/usr/bin/clang', 1)!
		assert vm.native_type_names.len == native_type_name_count
		for name in vm.native_type_names {
			if name != unsafe { nil } { assert vm.heap_roots().contains(voidptr(name)) }
		}
		vm.diagnose_native_code(true)!
		for source in [
			'type(undefined)==="undefined" && type(null)==="object" && type(false)==="boolean" && type(42)==="number" && type("x")==="string" && type(Symbol())==="symbol" && type(1n)==="bigint"',
			'type({})==="object" && type(function(){})==="function" && type(new Proxy(function(){},{}))==="function"',

			'same("","") && ne("","x") && ne("x","xy") && same("long class name","long "+"class name")',
			'eq("function","function") && !ne("a","a") && ne("a","b")',
			'same("x\\u0000y","x\\u0000y") && diff("x\\u0000y","x\\u0000z")',
			'same("\\ud800","\\ud800") && diff("\\ud800","\\ud801") && same("😀","😀")',
			'!same(NaN,NaN) && same(0,-0) && !diff(42,42.0)',
			'same(0.25,0.25) && diff(-0.25,0.25) && same(Infinity,Infinity) && diff(Infinity,-Infinity)',
			'eq(null,undefined) && !same(null,undefined) && diff(null,undefined)',
			'isNullish(null) && isNullish(undefined) && !notNullish(null) && !notNullish(undefined) && !isNullish(false) && !isNullish(0) && !isNullish(0n) && !isNullish("") && notNullish(Symbol())',
			'var obj={valueOf(){throw 42}}; !isNullish(obj) && notNullish(obj) && shadow(1,"1") && !shadow(null,0) && shadow(null,void 0)',
			'var cell={};coalesce(null,7)===7 && coalesce(undefined,7)===7 && coalesce(false,7)===false && coalesce(0,7)===0 && coalesce(cell,7)===cell',
			'var o={};same(o,o) && !same(o,{}) && eq(o,o) && ne(o,{})',
			'var s=Symbol();same(s,s) && ne(s,Symbol()) && !same(s,"x")',
			'eq(true,1) && eq(false,"0") && eq("42",42) && !same("42",42)',
			'eq(42n,42) && same(42n,42n) && ne(42n,43n)',
			'diff(42n,42) && diff(42,42n) && !same(42n,"42") && diff(42n,43n)',
			'var n=0;var o={valueOf(){n++;return 42}};eq(o,42) && n===1 && !same(o,42) && n===1',
			'var threw=false;try{eq({valueOf(){throw 42}},42)}catch(e){threw=e===42}threw',
			'truth("") && !truth("x") && !truth("\\u0000") && !truth("\\ud800") && truth(0n) && !truth(1n)',
			'truth(undefined) && truth(null) && truth(false) && !truth(true) && truth(NaN) && truth(-0) && !truth(-1) && !truth(0.5) && !truth(Infinity) && !truth(Symbol()) && !truth({})',
			'!truth(-Infinity) && !truth(5e-324) && !truth(-5e-324) && truth(+0) && truth(0/-1)',
		] {
			mut script := Script.parse(source, vm.realm(), 'native-primitives-check.js', unsafe { nil })!
			assert vm.run(mut script)!.to_boolean(), source
		}
		activity := vm.diagnose_native_code(false)!
		fast_counts << activity.fast_steps
		slow_counts << activity.slow_steps
		assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
		vm.close_native_code()!
		os.rmdir_all(cache)!
	}
	assert fast_counts[1] > fast_counts[0] && slow_counts[1] < slow_counts[0]
}

fn test_native_primitive_operations_preserve_exact_budget_exhaustion() {
	defer { set_native_primitive_ops_for_testing(true) }
	mut results_by_mode := [][]string{}
	for mode in 0 .. 3 {
		set_native_primitive_ops_for_testing(mode == 2)
		cache := os.join_path(os.temp_dir(), 'vox-native-primitives-budget-' + rand.uuid_v4())
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut script := Script.parse('function check(a,b){if(null!=a){return typeof a==="string" && a==b && a===b}return null==a && a!=b}check("class name","class name") && check(null,0)', vm.realm(), 'native-primitives-budget.js', unsafe { nil })!
		assert vm.run(mut script)!.to_boolean()
		vm.compile_native_code(cache, '/usr/bin/clang', 1)!
		vm.use_native_code(mode != 0)!
		mut results := []string{}
		for budget in 1 .. 100 {
			if value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(budget)}) {
				results << value.str()
			} else {
				assert is_throw_completion(err)
				results << thrown_value(err).as_object().error_message() or { '' }
			}
			assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
			assert !vm.instruction_budget_active
		}
		results_by_mode << results
		vm.close_native_code()!
		os.rmdir_all(cache)!
	}
	assert results_by_mode[0] == results_by_mode[1] && results_by_mode[1] == results_by_mode[2]
}

fn test_native_dynamic_nullish_equality_keeps_non_nullish_coercion_in_the_vm() {
	for bulk in [false, true] {
		native_bulk_functions_for_test = bulk
		defer { native_bulk_functions_for_test = false }
		directory := os.join_path(os.temp_dir(), 'vox-native-dynamic-nullish-' + rand.uuid_v4())
		defer { os.rmdir_all(directory) or {} }
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		defer { vm.close_native_code() or {} }
		mut setup := Script.parse('
			function compare(a,b,invert) {
				let left = a, right = b;
				let result;
				if (invert === true) result = left != right;
				else result = left == right;
				return result;
			}
			compare(null, undefined, false);
		', vm.realm(), 'native-dynamic-nullish-setup.js', unsafe { nil })!
		assert vm.run(mut setup)!.as_bool()
		mut tier := vm.native_tier or { panic('Missing native tier') }
		if bulk {
			body := tier.observed.filter(it.name.str() == 'compare')[0]
			assert body.instructions.len >= native_bulk_function_minimum
			plan := native_bulk_function(body, native_bulk_function_minimum)!
			equality := plan.steps.filter(it[0] == native_bulk_function_primitive_base + u32(OpCode.loose_equals)
				|| it[0] == native_bulk_function_primitive_base + u32(OpCode.loose_inequals))
			assert equality.len == 2
			assert equality.all(it[4] == u32(native_dynamic_nullish_equality))
		}
		selection := tier.observed
		build := prepare_native_library(selection, directory, '/usr/bin/clang', bulk)!
		compiled := build.load(build.compile()!)!
		tier.handle = compiled.handle
		tier.profiling = false
		for index, body in selection { tier.set_native_entry(body, compiled.entries[index]) }
		vm.use_native_code(true)!
		vm.diagnose_native_code(true)!
		mut checks := Script.parse('
			let calls = 0;
			let object = { [Symbol.toPrimitive]() { calls++; throw 42; } };
			let both = compare(null, void 0, false);
			let different = compare(Symbol(), null, true) && !compare(1n, void 0, false)
				&& compare(null, object, true) && !compare(object, void 0, false);
			let threw = false;
			try { compare(object, 42, false); } catch (error) { threw = error === 42; }
			both && different && compare("42", 42, false) && compare(1n, 1, false)
				&& threw && calls === 1;
		', vm.realm(), 'native-dynamic-nullish-check.js', unsafe { nil })!
		assert vm.run_with_limits(mut checks, ExecutionLimits{max_instructions: 10000})!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert activity.entries == 8
		mut fallbacks := u64(0)
		for row in activity.generic_fallbacks {
			if row.opcode in ['loose_equals', 'loose_inequals'] { fallbacks += row.steps }
		}
		assert fallbacks == if native_dynamic_nullish_equality { u64(3) } else { u64(7) }
		assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
	}
}

fn test_native_strict_equality_keeps_bigint_content_comparison_in_the_vm() {
	directory := os.join_path(os.temp_dir(), 'vox-native-strict-equality-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut setup := Script.parse('function same(a,b){return a===b} same(1,1)', vm.realm(),
		'native-strict-equality-setup.js', unsafe { nil })!
	vm.run(mut setup)!
	vm.compile_native_code(directory, '/usr/bin/clang', 1)!
	for source, slow_steps in {
		'!same(42n,42) && !same(42,42n)': u64(0)
		'same(42n,40n+2n) && !same(42n,43n)': u64(2)
	} {
		vm.diagnose_native_code(true)!
		mut script := Script.parse(source, vm.realm(), 'native-strict-equality.js', unsafe { nil })!
		assert vm.run(mut script)!.to_boolean(), source
		activity := vm.diagnose_native_code(false)!
		assert activity.entries == 2 && activity.fast_steps > 0
		assert activity.slow_steps == slow_steps
	}
}
