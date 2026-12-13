module libjs

// call() enters ordinary functions' bodies directly; every other callable
// kind keeps its own [[Call]].
fn test_call_dispatches_each_function_kind() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var r=[];r.push([1].map(function(x){return x+1})[0]);r.push([1].map(x=>x+2)[0]);function* g(){yield 4}r.push([g].map(f=>f().next().value)[0]);async function a(){return 5}r.push(typeof [a].map(f=>f())[0].then);class C{constructor(){this.v=6}}try{[C].map(f=>f())}catch(e){r.push(e instanceof TypeError?6:0)}r.push([1].map(function(x){return x+this.k}.bind({k:6}))[0]);r.push(Reflect.apply(function(){return this===undefined?8:0},undefined,[]));r.join()',
		vm.realm(), 'call-dispatch.js', unsafe { nil })!
	result := vm.run(mut script)!
	assert result.is_string()
	assert result.as_string().str() == '2,3,4,function,6,7,0'
}

fn test_short_call_switches_between_concrete_and_dynamic_callees() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		"use strict";
		let receiver = { offset: 8 };
		function plain(x) { return this.offset + (x || 0); }
		function invoke(method) {
			receiver.method = method;
			return [receiver.method(), receiver.method(2)];
		}
		let hits = 0;
		let proxy = new Proxy(plain, { apply(target, self, args) {
			hits++;
			return Reflect.apply(target, self, args) + 1;
		} });
		function fail(x) { throw x; }
		const totals = [invoke(plain).join(), invoke(proxy).join(), hits, Math.abs(-4)];
		try { fail("caught"); } catch (error) { totals.push(error); }
		let effects = 0;
		try { (3)(effects++); } catch (error) { totals.push(error instanceof TypeError, effects); }
		totals.join("|");
	', vm.realm(), 'short-call-targets.js', unsafe { nil })!
	result := vm.run(mut script)!
	assert result.as_string().str() == '8,10|9,11|2|4|caught|true|1'
	activity := vm.diagnose_native_code(false)!
	assert (activity.direct_short_call_targets > 0) == (direct_short_call_targets && compact_call_dispatch)
	assert vm.interpreter_stack().depth() == 0
	assert vm.execution_context_stack().len == 1
}
