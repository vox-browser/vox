module libjs

import math

fn test_to_length_keeps_int32_boundaries_and_fallback_coercion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for input in [i32(-2147483648),-1,0,1,2147483647] {
		assert Value.from_i32(input).to_length(mut vm)! == if input > 0 {u64(input)} else {0}
	}
	assert Value.from_f64(-0.0).to_length(mut vm)! == 0
	assert Value.from_f64(math.nan()).to_length(mut vm)! == 0
	assert Value.from_f64(2147483648.75).to_length(mut vm)! == 2147483648
	assert Value.from_string(vm.create_string_from_str('23.9')).to_length(mut vm)! == 23
	mut script := Script.parse('var calls=0;var length={valueOf(){calls++;return 2.9}};var result=Array.prototype.slice.call({0:1,1:2,2:3,length});calls===1&&result.length===2&&result[1]===2',vm.realm(),'to-length.js',unsafe {nil})!
	assert vm.run_with_limits(mut script,ExecutionLimits{max_instructions:100000})!.as_bool()
}
