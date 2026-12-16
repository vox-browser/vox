// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn run_object_is_script(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'object-is.js', unsafe { nil })!
	return vm.run(mut script)
}

fn test_object_is_dispatch_preserves_same_value_and_observable_calls() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	direct_object_is_test_calls = 0
	assert run_object_is_script(mut vm, '
		var eq = Object.is, x = {}, symbol = Symbol("s"), count = 0;
		var p = new Proxy(x, {get(){ throw 1 }});
		Object.is = function is(a,b) { count++; return false };
		eq(NaN,NaN) && !eq(0,-0) && eq(-0,-0) && eq(1,1.0) &&
		eq("abc", "a"+"bc") && eq(12n,12n) && !eq(12n,12) &&
		eq(symbol,symbol) && !eq(symbol,Symbol("s")) &&
		eq(p,p) && !eq(x,p) && eq.call(null,x,x) &&
		eq() && eq(undefined) && !eq(1) && eq(1,1,count++) &&
		!Object.is(x,x) && count===2
	')!.as_bool()
	assert (direct_object_is_test_calls > 0) == use_direct_object_is()
}

fn test_direct_object_is_preserves_stack_exhaustion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	eq := run_object_is_script(mut vm, 'Object.is')!
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_ + frame_size_in_bytes(2) - 1
	args := [Value.from_i32(1), Value.from_i32(1)]
	if _ := call(mut vm, eq, js_undefined(), args) {
		assert false, 'expected stack exhaustion'
	} else {
		assert is_throw_completion(err)
	}
	stack.limit = limit
	assert call(mut vm, eq, js_undefined(), args)!.as_bool()
}
