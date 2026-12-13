module libjs

import math

fn test_constant_operands_compare_encoded_values_even_after_a_bucket_collision() {
	mut generator := BytecodeGenerator{executable: &Executable{}}
	first := generator.constant(Value.from_i32(0))
	// 0 and 17 hash to the same entry. A collision can evict an index,
	// but it must never change the value denoted by an existing operand.
	second := generator.constant(Value.from_i32(17))
	zero_again := generator.constant(Value.from_i32(0))
	assert first != second
	assert generator.executable.constants[first.index()].as_i32() == 0
	assert generator.executable.constants[second.index()].as_i32() == 17
	assert generator.executable.constants[zero_again.index()].as_i32() == 0

	undefined_first := generator.constant(js_undefined())
	negative_zero := generator.constant(Value.from_f64(math.copysign(0.0, -1.0)))
	assert negative_zero != zero_again
	assert math.signbit(generator.executable.constants[negative_zero.index()].as_double())
	undefined_again := generator.constant(js_undefined())
	assert (undefined_first == undefined_again) == reuse_constant_operands

	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	object := Value.from_object(Object.create(vm.realm(), none))
	distinct := Value.from_object(Object.create(vm.realm(), none))
	first_object := generator.constant(object)
	second_object := generator.constant(object)
	other_object := generator.constant(distinct)
	assert first_object != second_object
	assert first_object != other_object
	assert voidptr(generator.executable.constants[other_object.index()].as_object()) == voidptr(distinct.as_object())
}

fn test_compiled_calls_and_literals_use_their_own_constant_values() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('
		function printPair(x, y) { return Object.is(x, -0) && Object.is(y, 0) }
		function verify() {
			let values = [null, true, 17, 17, 0, -0, 17];
			return printPair(values[5], values[4]) && values[0] === null &&
				values[1] === true && values[2] + values[3] + values[6] === 51;
		}
		verify(); verify();
	', vm.realm(), 'constant-operands.js', unsafe { nil })!
	assert vm.run(mut script)!.to_boolean()
	activity := vm.realm().function_compilation_stats()
	assert activity.compiled == 2
	assert activity.constant_slots > 0
	assert activity.instruction_rows > activity.constant_slots
}
