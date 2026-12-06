module libjs

fn test_interpreted_tagged_integers_keep_number_edges_and_coercion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		function operations(a, b) {
			let next = a, previous = b;
			next++;
			previous--;
			return [a+b, a-b, a*b, a<b, a<=b, a>b, a>=b, next, previous];
		}
		const small = operations(-3, 2);
		const wide = operations(2147483647, -2147483648);
		const zero = operations(0, -3);
		const negativeZero = operations(-3, 0);
		const doubles = operations(-0, 0.5);
		const big = operations(2n, -4n);
		const trace = [];
		const object = { valueOf() { trace.push("coerce"); return 2; } };
		const coerced = operations(object, 3);
		small.join(",") === "-1,-5,-6,true,true,false,false,-2,1" &&
		wide[0] === -1 && wide[1] === 4294967295 &&
		wide[2] === -4611686016279904256 &&
		wide[7] === 2147483648 && wide[8] === -2147483649 &&
		Object.is(zero[0], -3) && Object.is(zero[2], -0) &&
		Object.is(negativeZero[2], -0) && Object.is(doubles[2], -0) && doubles[1] === -0.5 &&
		big[0] === -2n && big[2] === -8n && big[7] === 3n &&
		coerced[0] === 5 && coerced[2] === 6 && coerced[7] === 3 &&
		trace.length === 8;
	', vm.realm(), 'tagged-integer-operations.js', unsafe { nil })!
	assert vm.run(mut script)!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	if inline_interpreter_dispatch && interpreted_tagged_integer_arithmetic {
		assert activity.interpreted_tagged_integer_steps >= 36
	} else {
		assert activity.interpreted_tagged_integer_steps == 0
	}
}
