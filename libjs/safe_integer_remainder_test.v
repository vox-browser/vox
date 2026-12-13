module libjs

import math

fn test_positive_safe_integer_remainders_keep_ieee_fallbacks() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for operands in [[f64(9007199254740991),97],[f64(4294967295),65536],[f64(1),2],[f64(10),5]] {
		assert mod_(mut vm,Value.from_f64(operands[0]),Value.from_f64(operands[1]))!.as_double() == math.fmod(operands[0],operands[1])
	}
	assert mod_(mut vm,Value.from_f64(5.5),Value.from_f64(2))!.as_double() == 1.5
	assert mod_(mut vm,Value.from_f64(5),Value.from_f64(math.inf(1)))!.as_double() == 5
	assert math.signbit(mod_(mut vm,Value.from_f64(-4),Value.from_f64(2))!.as_double())
	assert math.is_nan(mod_(mut vm,Value.from_f64(1),Value.from_f64(0))!.as_double())
	assert math.is_nan(mod_(mut vm,Value.from_f64(math.inf(1)),Value.from_f64(2))!.as_double())
	mut script := Script.parse('var calls=[];var a={valueOf(){calls.push("a");return 9007199254740991}},b={valueOf(){calls.push("b");return 97}};var result=a%b;result===31&&calls.join("")==="ab"&&11n%3n===2n',vm.realm(),'integer-remainder.js',unsafe {nil})!
	assert vm.run_with_limits(mut script,ExecutionLimits{max_instructions:100000})!.as_bool()
}
