module libjs

fn inline_pure_eval(source string) !string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'inline-pure-ops.js', unsafe { nil })!
	value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 200000 })!
	assert value.is_string(), source
	return value.as_string().str()
}

// Inline strict equality, ToBoolean branches and logical not agree with the
// generic operations for every value kind, including uninitialized operands.
fn test_inline_strict_equality_branches_and_not_match_generic_semantics() {
	for source, expected in {
		'(function(){var o={},p={},s=Symbol(),t=Symbol(),u,n=null;return [o===o,o===p,s===s,s===t,u===undefined,n===null,u===n,n!==u,true===true,true===false,1===1.0,NaN===NaN,0===-0,1==="1",o!==o].join()})()': 'true,false,true,false,true,true,false,true,true,false,true,false,true,false,false'
		'(function(){var a="abc",b="ab"+"c",c="abd",d="ab",e="";return [a===b,a===c,a===d,a!==d,e==="",e===a,"x"===String.fromCharCode(120)].join()})()': 'true,false,false,true,true,false,true'
		'(function(){var a=1n,b=1n,c=2n;return [a===b,a===c,a!==c,a===1].join()})()': 'true,false,true,false'
		'(function(){var r=[];var vs=[0,-0,NaN,1,-1,"",""+"x","0",null,undefined,{},[],Symbol(),0n,1n,true,false];for(var i=0;i<vs.length;i++){var v=vs[i];var t=0;if(v)t=1;r.push(t+(!v?"n":"y"))}return r.join()})()': '0n,0n,0n,1y,1y,0n,1y,1y,0n,0n,1y,1y,1y,0n,1y,1y,0n'
		'(function(){var x=0,y="",z;var c=0;while(!x){x++;c++}do{c++}while(y);for(;z;){c=-1}return String(c+(!!z?1:0)+(!x?10:20))})()': '22'
		'(function(){try{if(q){}let q=1}catch(e){return e.name}})()': 'ReferenceError'
		'(function(){try{return String(!q);let q=1}catch(e){return e.name}})()': 'ReferenceError'
		'(function(){try{return String(q===1);let q=1}catch(e){return e.name}})()': 'ReferenceError'
	} {
		assert inline_pure_eval(source)! == expected, source
	}
}

fn test_inline_strict_equality_compares_tagged_values_without_coercion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut script := Script.parse('function same(a, b) {return a === b}
		function different(a, b) {return a !== b}
		var object = { valueOf() { throw Error("coercion") } };
		[same(undefined, undefined), same(null, undefined), same(false, 0),
		 same(object, undefined), same(-2147483648, -2147483648),
		 different(2147483647, 2147483646), same(0, -0), same(NaN, NaN),
		 same(String.fromCharCode(55296, 97), String.fromCharCode(55296, 97)),
		 different(String.fromCharCode(55296, 97), String.fromCharCode(56320, 97)),
		 same(BigInt("9007199254740993"), BigInt("9007199254740993")),
		 different(BigInt("9007199254740993"), BigInt("9007199254740992"))].join()',
		vm.realm(), 'tagged-equality.js', unsafe { nil })!
	result := vm.run(mut script)!
	assert result.as_string().str() == 'true,false,false,false,true,true,true,false,true,true,true,true'
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	if inline_tagged_strict_equality && inline_interpreter_dispatch {
		assert activity.interpreted_tagged_strict_equality_steps >= 6
	} else {
		assert activity.interpreted_tagged_strict_equality_steps == 0
	}
	if direct_strict_value_equality && inline_tagged_strict_equality && inline_interpreter_dispatch {
		assert activity.interpreted_direct_strict_equality_steps >= 6
	} else {
		assert activity.interpreted_direct_strict_equality_steps == 0
	}
}

fn test_inline_loose_nullish_comparisons_skip_coercion_and_keep_exceptions() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		function eq(a, b) { return a == b; }
		function ne(a, b) { return a != b; }
		function catchHere(a, b) { try { return a != b; } catch (error) { return error; } }
		let calls = 0;
		let object = { [Symbol.toPrimitive]() { calls++; throw 42; } };
		let numberObject = { valueOf() { calls++; return 42; } };
		let threw = false;
		try { eq(object, 42); } catch (error) { threw = error === 42; }
		eq(null, void 0) && !ne(void 0, null) && ne(null, object) &&
			!eq(object, void 0) && ne(Symbol(), null) && !eq(null, 1n) &&
			eq("42", 42) && !eq(false, null) && eq(numberObject, 42) &&
			catchHere(object, 42) === 42 && threw && calls === 3;
	', vm.realm(), 'inline-loose-nullish.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 10000})!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	assert activity.interpreted_loose_nullish_steps == if inline_loose_equality
		&& inline_interpreter_dispatch { u64(7) } else { u64(0) }
	assert vm.interpreter_stack().depth() == 0 && vm.execution_context_stack().len == 1
}

fn test_strict_identity_with_mixed_cell_types_and_boxed_values() {
	assert inline_pure_eval('
		function same(a, b) { return a === b }
		var s = Symbol("key"), o = { valueOf() { throw Error("coercion") } };
		[same(o, o), same(o, {}), same(o, s), same(s, o),
			same(s, s), same(s, Symbol("key")), same(s, "key"), same("key", s),
			same(Object(s), s), same(o, 1n), same(1n, o)].join();
	')! == 'true,false,false,false,true,false,false,false,false,false,false'
}
