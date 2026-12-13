module libjs

fn in_place_update_eval(source string, in_place bool) !string {
	in_place_discarded_updates_disabled_for_test = !in_place
	defer { in_place_discarded_updates_disabled_for_test = false }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'in-place-updates.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 1000000 })!.to_primitive_string(mut vm)!.str()
}

fn in_place_update_function(source string, in_place bool) &Executable {
	in_place_discarded_updates_disabled_for_test = !in_place
	defer { in_place_discarded_updates_disabled_for_test = false }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var f=${source};f(3);f', vm.realm(), 'in-place-updates.js', unsafe { nil }) or { panic(err) }
	value := vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 1000000 }) or { panic(err) }
	mut function := value.as_object().callable() or { panic('Missing callable') }
	if mut function is ECMAScriptFunction { return function.executable }
	panic('Expected ECMAScript function')
}

// ++, -- and compound assignments whose result is unused update a register
// local in place, with the same conversions, errors, evaluation order and
// binding semantics as the copying form.
fn test_discarded_updates_keep_conversions_errors_and_bindings() {
	cases := [
		'function f(n){var s=0;for(let i=0;i<n;i++)s+=i;for(var j=n;j>0;--j)s+=j;return s}String(f(4))',
		'function f(){var a="5";a++;var b=true;++b;var c=null;c--;var d;d++;var e=1n;e++;return [a,typeof a,b,c,d,e,typeof e].join()}f()',
		'function f(){var s=Symbol();try{s++}catch(x){return x instanceof TypeError}return false}String(f())',
		'function f(){const k=1;try{k++}catch(x){return x instanceof TypeError&&k===1}return false}String(f())',
		'function f(){try{t++}catch(x){return x instanceof ReferenceError}let t=1;return false}String(f())',
		'function f(){var o={valueOf(){return 7}};o++;return o}String(f())',
		'function f(){var fs=[];for(let i=0;i<3;i++)fs.push(()=>i);return fs.map(g=>g()).join()}f()',
		'function f(){var x=1;with({x:5}){x++}return x}String(f())',
		'function f(){var n=0;var g=()=>n;n++;n++;return g()}String(f())',
		'function f(){var i=0;for(;i<3;i++);return i}String(f())',
		'var g=0;for(var q=0;q<3;q++)g++;String(g)+String(q)',
		'function f(){var s=0,t="",u=3,w=1n;for(var i=0;i<5;i++){s+=i;s*=2;t+="a"+i;u**=1;u<<=1;u>>>=1;w+=1n}return [s,t,u,w].join()}f()',
		'function f(){var s=1;s+=(s=5,1);var t=2;t*=t;return s+":"+t}f()',
		'function f(){var s=1;s+={valueOf(){s=10;return 2}};return s}String(f())',
		'function f(){const k=1;try{k+=1}catch(x){return x instanceof TypeError&&k===1}return false}String(f())',
		'function f(){try{t+=1}catch(x){return x instanceof ReferenceError}let t=1;return false}String(f())',
		'function f(){var s=0;var g=()=>s;s+=4;s-=1;return g()}String(f())',
		'function f(){var a=null;a+=1;var b;b-=1;var c="x";c-=1;return [a,b,c].join()}f()',
	]
	for item in cases {
		expected := in_place_update_eval(item, false) or { panic('${item} copy: ${err}') }
		actual := in_place_update_eval(item, true) or { panic('${item} in place: ${err}') }
		assert actual == expected, '${item}: ${actual} != ${expected}'
	}
	assert in_place_update_eval(cases[0], true)! == '16'
	assert in_place_update_eval(cases[1], true)! == '6,number,2,-1,NaN,2,bigint'
	// The update of a register loop counter is one in-place increment.
	source := 'function(n){var s=0;for(let i=0;i<n;i++){s+=i}return s}'
	copied := in_place_update_function(source, false)
	updated := in_place_update_function(source, true)
	assert copied.instructions.any(it.op == .to_numeric)
	assert !updated.instructions.any(it.op == .to_numeric)
	assert updated.instructions.any(it.op == .increment && it.dst == it.lhs)
	assert updated.instructions.len == copied.instructions.len - 3
	// `s+=i` adds into the register local instead of a temporary.
	assert updated.instructions.any(it.op == .add && it.dst == it.lhs)
}
