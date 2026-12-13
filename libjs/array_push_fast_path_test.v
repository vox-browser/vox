// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn array_push_eval(source string) string {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse(source, vm.realm(), 'array-push.js', unsafe { nil }) or { panic(err) }
	result := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 10000000}) or { panic(err) }
	return result.as_string().str()
}

// The packed append must stay indistinguishable from the specification's
// Set sequence, including inherited index setters, frozen or non-writable
// arrays, holes and exotic prototypes, which keep the general path.
fn test_array_push_keeps_specification_behavior() {
	assert array_push_eval('var a=[1,2];var n=a.push(3,4);[n,a.length,a.join(","),Object.getOwnPropertyDescriptor(a,3).writable].join("|")') == '4|4|1,2,3,4|true'
	assert array_push_eval('var a=[];for(var i=0;i<5000;i++)a.push(i);""+[a.length,a[4999],a.indexOf(1234)]') == '5000,4999,1234'
	assert array_push_eval('var log=[];Object.defineProperty(Array.prototype,2,{set(v){log.push("set:"+v)},configurable:true});var a=[0,1];a.push(9);delete Array.prototype[2];[a.length,a.hasOwnProperty(2),log.join()].join("|")') == '3|false|set:9'
	assert array_push_eval('var seen="";Object.defineProperty(Object.prototype,1,{set(v){seen="object:"+v},configurable:true});var a=[0];a.push(7);delete Object.prototype[1];[a.length,a.hasOwnProperty(1),seen].join("|")') == '2|false|object:7'
	assert array_push_eval('var a=Object.freeze([1]);var r;try{a.push(2);r="no"}catch(e){r=e instanceof TypeError}""+[r,a.length]') == 'true,1'
	assert array_push_eval('var a=[1];Object.defineProperty(a,"length",{writable:false});var r;try{a.push(2);r="no"}catch(e){r=e instanceof TypeError}""+[r,a.length,a.hasOwnProperty(1)]') == 'true,1,false'
	assert array_push_eval('var a=[1,,3];a.push(4);""+[a.length,1 in a,a[3]]') == '4,false,4'
	assert array_push_eval('var p=new Proxy([],{set(t,k,v,r){t[k]=v*2;return true}});var a=[5];Object.setPrototypeOf(a,p);a.push(6);""+[a.length,a[1]]') == '2,12'
	// A remembered index-free prototype must notice a later index property.
	assert array_push_eval('var a=[];for(var i=0;i<4;i++)a.push(i);var seen="";Object.defineProperty(Object.prototype,4,{set(v){seen="late:"+v},configurable:true});a.push(9);var b=[];for(var j=0;j<4;j++)b.push(j);delete Object.prototype[4];a.push(10);[a.length,a.hasOwnProperty(4),seen,a[5],b.length].join("|")') == '6|false|late:9|10|4'
	assert array_push_eval('var o={length:1,0:"x"};var n=Array.prototype.push.call(o,"y");""+[n,o.length,o[1]]') == '2,2,y'
}
