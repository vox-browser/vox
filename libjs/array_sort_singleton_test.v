// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn array_sort_singleton_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'array-sort-singleton.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions:100000})
}

// Sorting a frozen singleton used to read and write index 0, and the write to
// a frozen array throws a TypeError.
fn test_sorting_frozen_singleton_and_empty_arrays_does_not_throw() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert array_sort_singleton_eval(mut vm, 'var a=Object.freeze([5]);a.sort()===a&&a.length===1&&a[0]===5')!.as_bool()
	assert array_sort_singleton_eval(mut vm, 'var a=Object.freeze([{}]);a.sort((x,y)=>0)===a')!.as_bool()
	assert array_sort_singleton_eval(mut vm, 'var a=Object.freeze([]);a.sort()===a&&a.length===0')!.as_bool()
}

// A length 0 or 1 receiver needs no indexed get, has, set or delete. The
// length getter is still observed exactly once.
fn test_sorting_short_array_likes_performs_no_indexed_accesses() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert array_sort_singleton_eval(mut vm, 'var reads=0,indexed=0;var o={get length(){reads++;return 1},get 0(){indexed++;throw new Error("get")},set 0(v){indexed++;throw new Error("set")}};Array.prototype.sort.call(o)===o&&reads===1&&indexed===0')!.as_bool()
	assert array_sort_singleton_eval(mut vm, 'var touched=0;var p=new Proxy({length:1,0:"x"},{get(t,k){if(k!=="length")touched++;return t[k]},has(t,k){touched++;return k in t},set(t,k,v){touched++;t[k]=v;return true},deleteProperty(t,k){touched++;return delete t[k]}});Array.prototype.sort.call(p)===p&&touched===0')!.as_bool()
	assert array_sort_singleton_eval(mut vm, 'var reads=0;var o={get length(){reads++;return 0}};Array.prototype.sort.call(o)===o&&reads===1')!.as_bool()
}

// The early return happens after comparator validation, which still throws
// before length is read.
fn test_singleton_sort_still_validates_the_comparator_first() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert array_sort_singleton_eval(mut vm, 'var caught=false;try{Object.freeze([1]).sort(1)}catch(e){caught=e instanceof TypeError}caught')!.as_bool()
	assert array_sort_singleton_eval(mut vm, 'var reads=0,caught=false;var o={get length(){reads++;return 1}};try{Array.prototype.sort.call(o,{})}catch(e){caught=e instanceof TypeError}caught&&reads===0')!.as_bool()
}
