// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn run_has_own_script(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'has-own.js', unsafe { nil })!
	return vm.run(mut script)
}

fn test_direct_has_own_distinguishes_own_inherited_holes_and_replaced_methods() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	direct_has_own_test_calls = 0
	assert run_has_own_script(mut vm, '
		var own=Object.prototype.hasOwnProperty, s=Symbol("a"), a=[,3];
		var o=Object.create({inherited: 1});
		Object.defineProperty(o,"a",{get(){throw 1},configurable:true});
		o[s]=undefined;
		var ok=o.hasOwnProperty("a") && o.hasOwnProperty(s) &&
			!o.hasOwnProperty("inherited") && !o.hasOwnProperty(Symbol("a")) &&
			a.hasOwnProperty("length") && a.hasOwnProperty("1") &&
			!a.hasOwnProperty("0") && !a.hasOwnProperty("01");
		delete o.a;
		Object.prototype.hasOwnProperty=function hasOwnProperty(){return 42};
		ok && !own.call(o,"a") && own.call(o,s) && o.hasOwnProperty("a")===42
	')!.as_bool()
	assert (direct_has_own_test_calls > 0) == (direct_has_own && !native_function_profile_enabled)
}

fn test_direct_has_own_preserves_proxy_traps_key_coercion_and_boxing() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert run_has_own_script(mut vm, '
		var own=Object.prototype.hasOwnProperty, o={}, log="";
		var proxy=new Proxy(o,{getOwnPropertyDescriptor(t,k){log+=k;throw 17}});
		var key={toString(){log+="k";o.x=1;return "x"}};
		var caught=false;try{own.call(proxy,"p")}catch(e){caught=e===17}
		var ok=own.call(o,key);
		try{own.call(null,key)}catch(e){log+=e.name}
		caught && ok && log==="pkkTypeError" && own.call("abc","1") &&
			own.call(new Uint8Array(2),"0") && !own.call(o,"missing",1)
	')!.as_bool()
}

fn test_direct_has_own_preserves_stack_exhaustion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	own := run_has_own_script(mut vm, 'Object.prototype.hasOwnProperty')!
	receiver := run_has_own_script(mut vm, '({x:1})')!
	args := [Value.from_string(vm.create_string_from_str('x'))]
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_ + frame_size_in_bytes(1) - 1
	if _ := call(mut vm, own, receiver, args) {
		assert false, 'expected stack exhaustion'
	} else {
		assert is_throw_completion(err)
	}
	stack.limit = limit
	assert call(mut vm, own, receiver, args)!.as_bool()
}
