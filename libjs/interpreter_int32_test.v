module libjs

fn test_inline_int32_arithmetic_keeps_javascript_number_results() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		function add(a,b){return a+b}
		function sub(a,b){return a-b}
		function mul(a,b){return a*b}
		function inc(a){return ++a}
		function dec(a){return --a}
		function compare(a,b){return (a<b) && (a<=b) && (b>a) && (b>=a)}
		var coercions=0;
		var coerced=add({valueOf(){coercions++;return 41}},1);
		add(10,32)===42 && sub(43,1)===42 && mul(6,7)===42 &&
		add(2147483647,1)===2147483648 && sub(-2147483648,1)===-2147483649 &&
		mul(2147483647,2147483647)===4611686014132420609 &&
		inc(2147483647)===2147483648 && dec(-2147483648)===-2147483649 &&
		1/mul(0,-7)===-Infinity && 1/mul(-7,0)===-Infinity && 1/mul(0,7)===Infinity &&
		1/mul(-0,-7)===Infinity && coerced===42 && coercions===1 &&
		add(0.5,1)===1.5 && compare(-2147483648,2147483647) && compare(-0,0.25) &&
		!compare(NaN,42) && add("x",1)==="x1" && add(20n,22n)===42n
	', vm.realm(), 'interpreter-int32.js', unsafe { nil })!
	assert vm.run(mut script)!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	assert (activity.interpreted_int32_steps > 0) == (inline_int32_arithmetic && inline_interpreter_dispatch)
}
