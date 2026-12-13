module libjs

fn constant_keys_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'constant-keys.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!
	assert value.is_string(), source
	return value.as_string().str()
}

// String constant keys reuse the operand's string storage. Index-like strings,
// computed and symbol keys, accessors, prototypes and literals keep their
// ToPropertyKey results.
fn test_constant_property_keys_match_to_property_key() {
	constant_key_hits = 0
	for source, expected in {
		'var o={a:1,"2":3,b:4};o.c=5;o["d"]=6;[o.a,o[2],o["2"],o.b,o.c,o.d,Object.keys(o).join("")].join()': '1,3,3,4,5,6,2abcd'
		'var o={};o["10"]=1;o[10]+=1;var a=[7,8];a["1"]=9;[o[10],a[1],a.length,Object.keys(o).join()].join()':  '2,9,2,10'
		'var k="x",s=Symbol("s"),o={[k]:1,[s]:2};o[k+"y"]=3;[o.x,o[s],o.xy].join()':                          '1,2,3'
		'var log=[],o={get g(){log.push("g");return 1},set g(v){log.push("s"+v)}};o.g=2;[o.g,log.join()].join()': '1,s2,g'
		'function P(){this.v=1}P.prototype.w=2;var p=new P;[p.v,p.w,"w" in p,p.hasOwnProperty("w")].join()':     '1,2,true,false'
		'function f(){var o={n:0};for(var i=0;i<5;i++){o.n=o.n+i}return o.n}[f(),f()].join()':                     '10,10'
		'var o={__proto__:{q:4},r:5};[o.q,o.r,Object.getPrototypeOf(o).q].join()':                                '4,5,4'
		'"use strict";var o=Object.freeze({f:1});var e;try{o.f=2}catch(x){e=x.name}[o.f,e].join()':               '1,TypeError'
	} {
		assert constant_keys_eval(source)! == expected, source
	}
	assert constant_key_hits > 0
}

fn test_constant_property_keys_follow_replaced_constants() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut receiver := vm.global_object()
	receiver.define_direct_property(PropertyName.from_str('1'), Value.from_i32(41), 0)
	receiver.define_direct_property(PropertyName.from_str('01'), Value.from_i32(42), 0)
	mut executable := &Executable{
		registers_and_locals_count: 6
		constants: [Value.from_object(receiver), js_undefined()]
		instructions: [
			Instruction{op: .get_property, dst: Operand.register(5), lhs: Operand.constant(0), rhs: Operand.constant(1)},
			Instruction{op: .end, lhs: Operand.register(5)},
		]
		bytecode_length: 2
	}
	for index, key in ['1', '01'] {
		executable.constants[1] = Value.from_string(vm.create_string_from_str(key))
		mut frame := ExecutionContext.create(6, executable.constants, 0)
		vm.push_execution_context_checked(mut frame)!
		result := vm.run_executable(mut frame, executable, 0, ExecutionLimits{})!
		vm.pop_execution_context()
		assert result.as_double() == 41 + index
	}
}
