// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn map_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'array-map.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 10000})
}

fn test_map_preserves_holes_callback_arguments_this_and_generic_receivers() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var source=[1,,3],context={},calls="";var result=source.map(function(v,i,o){"use strict";if(this!==context||o!==source)throw 1;calls+=i;return v+i},context);result!==source&&result.length===3&&result[0]===1&&!(1 in result)&&result[2]===5&&calls==="02"&&source[2]===3&&Array.prototype.map.length===1')!.as_bool()
	assert map_eval(mut vm, 'Array.prototype.map.call("ab",(v,i)=>v+i).join(",")==="a0,b1"&&Array.prototype.map.call({0:2,length:1},v=>v*21)[0]===42')!.as_bool()
	assert map_eval(mut vm, 'var d=Object.getOwnPropertyDescriptor(Array.prototype,"map");d.writable&&d.configurable&&!d.enumerable&&d.value.name==="map"')!.as_bool()
}

fn test_map_captures_length_and_observes_inherited_indices_and_live_mutations() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var log="",p={1:8},o=Object.create(p);Object.defineProperty(o,"length",{get(){log+="l";return 3}});Object.defineProperty(o,"0",{get(){log+="g";o[2]=9;return 7}});var r=Array.prototype.map.call(o,function(v,i){log+=i;return v+1});log==="lg012"&&r.join(",")==="8,9,10"&&Object.hasOwn(r,"1")')!.as_bool()
	assert map_eval(mut vm, 'var a=[1,2,3],n=0,r=a.map(function(v,i){n++;if(i===0){a.length=1;a[3]=4}return v});n===1&&r.length===3&&r[0]===1&&!(1 in r)&&!(2 in r)')!.as_bool()
	assert map_eval(mut vm, 'var a=[1],n=0;a.map(function(v){a.push(2);n++});n===1&&a.length===2')!.as_bool()
}

fn test_map_species_order_data_properties_and_no_final_length_assignment() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var a=[1,,3],log="",target={},setters=0;Object.defineProperty(Object.prototype,"0",{set(v){setters++},configurable:true});Object.defineProperty(target,"length",{value:7,writable:false});function Species(n){log+="s"+n;return target}Object.defineProperty(a,"constructor",{get(){log+="c";var c={};Object.defineProperty(c,Symbol.species,{get(){log+="p";return Species}});return c}});var r=a.map(v=>v*2);delete Object.prototype[0];r===target&&log==="cps3"&&setters===0&&r.length===7&&r[0]===2&&!(1 in r)&&r[2]===6')!.as_bool()
	assert map_eval(mut vm, 'var a=[];a.constructor={};a.constructor[Symbol.species]=null;Array.isArray(a.map(v=>v))')!.as_bool()
	assert map_eval(mut vm, 'var a=[],reads=0,caught=false;Object.defineProperty(a,"constructor",{get(){reads++;throw 9}});try{a.map(null)}catch(e){caught=e instanceof TypeError}caught&&reads===0')!.as_bool()
}

fn test_map_appends_only_to_unpublished_intrinsic_results() {
	defer { set_fresh_array_storage_for_testing(true) }
	for enabled in [false, true] {
		set_fresh_array_storage_for_testing(enabled)
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		map_eval(mut vm, 'var a=[1,,3], target=[40,40,40]')!
		diagnose_fresh_array_storage_for_testing(true)
		assert map_eval(mut vm, '
			var mapped=a.map(v=>v*2), d=Object.getOwnPropertyDescriptor(mapped,"2");
			mapped.length===3&&!Object.hasOwn(mapped,"1")&&mapped[0]===2
				&&d.value===6&&d.writable&&d.enumerable&&d.configurable
		')!.as_bool()
		assert diagnose_fresh_array_storage_for_testing(false) == if enabled { u64(2) } else { u64(0) }
		map_eval(mut vm, '
			function Species(){return target}
			a.constructor={};
			a.constructor[Symbol.species]=Species
		')!
		diagnose_fresh_array_storage_for_testing(true)
		assert map_eval(mut vm, '
			var mapped=a.map(function(v,i){if(i===2&&target[0]!==2)throw 1;return v*2});
			mapped===target&&target[0]===2&&target[1]===40&&target[2]===6
		')!.as_bool()
		assert diagnose_fresh_array_storage_for_testing(false) == 0
	}
}

fn test_map_preserves_abrupt_getter_callback_and_result_definition_completions() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var reason={},caught=false,reads=0,o={length:1};Object.defineProperty(o,"0",{get(){throw reason}});try{Array.prototype.map.call(o,()=>reads++)}catch(e){caught=e===reason}caught&&reads===0')!.as_bool()
	assert map_eval(mut vm, 'caught=false;var calls=0;try{[1,2].map(function(){calls++;throw reason})}catch(e){caught=e===reason}caught&&calls===1')!.as_bool()
	assert map_eval(mut vm, 'caught=false;var target={};Object.defineProperty(target,"1",{value:9});function Species(){return target}var a=[1,2];a.constructor={};a.constructor[Symbol.species]=Species;try{a.map(v=>v*2)}catch(e){caught=e instanceof TypeError}caught&&target[0]===2&&target[1]===9')!.as_bool()
	assert map_eval(mut vm, 'caught=false;var log="",o={};Object.defineProperty(o,"length",{get(){log+="l";return 0}});try{Array.prototype.map.call(o,null)}catch(e){caught=e instanceof TypeError}caught&&log==="l"')!.as_bool()
	assert map_eval(mut vm, 'caught=false;try{Array.prototype.map.call(null,()=>1)}catch(e){caught=e instanceof TypeError}caught')!.as_bool()
}

fn test_map_sparse_array_likes_consume_the_shared_execution_budget() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	if _ := map_eval(mut vm, 'Array.prototype.map.call({length:1000000},v=>v)') { assert false }
	assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
}

fn test_map_borrowed_arguments_survive_nested_mapping_and_retention() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	assert map_eval(mut vm, '
		var saved=[], source=[10,20], inner=[2,3];
		var mapped=source.map(function(v,i,o){
			saved[i]=arguments;
			return inner.map(x=>v+x)[i];
		});
		mapped.join() === "12,23" && saved[0] !== saved[1]
			&& saved[0][0] === 10 && saved[0][1] === 0 && saved[0][2] === source
			&& saved[1][0] === 20 && saved[1][1] === 1 && saved[1][2] === source
	')!.as_bool()
	assert vm.diagnose_native_code(false)!.map_stack_argument_calls == if array_map_stack_arguments { u64(6) } else { u64(0) }
}

@[heap]
struct MapArgumentRetainer {
mut:
	retained [][]Value
}

fn (retainer &MapArgumentRetainer) name_for_call_stack() Utf16String { return utf16_string('map callback') }
fn (retainer &MapArgumentRetainer) realm() ?&Realm { return none }
fn (mut retainer MapArgumentRetainer) internal_call(mut vm VM, receiver Value, arguments []Value) !Value {
	retainer.retained << arguments
	return arguments[0]
}

fn test_for_each_arguments_survive_nested_iteration_and_live_mutation() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, '
		var saved=[], source=[10,20,30], receiver={}, total=0;
		var result=source.forEach(function(v,i,o){
			"use strict";
			if(this!==receiver || o!==source || arguments.length!==3) throw 1;
			saved.push(arguments);
			[2,3].forEach(x=>{total+=x});
			if(i===0){delete o[1];o[2]=40;o.push(50)}
		},receiver);
		result===undefined && total===10 && saved.length===2 && saved[0]!==saved[1]
			&& saved[0][0]===10 && saved[0][1]===0 && saved[0][2]===source
			&& saved[1][0]===40 && saved[1][1]===2 && saved[1][2]===source
	')!.as_bool()
	assert map_eval(mut vm, '
		var seen=0;
		try {[1,2,3].forEach(v=>{seen+=v;if(v===2)throw 42})}
		catch(e){if(e!==42)throw e}
		seen===3
	')!.as_bool()
}

fn test_map_and_for_each_resolve_live_host_callbacks_and_give_custom_callables_owned_arguments() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	realm := vm.realm()
	original := NativeFunction.create(mut vm, realm, realm.function_prototype,
		fn (mut vm VM) !Value { return Value.from_i32(-1) }, 0, PropertyName.from_str('oldCallback'), none)
	mut callback := Object.create(realm, realm.function_prototype)
	callback.set_callable(FunctionObject(original))
	retainer := &MapArgumentRetainer{}
	replace := NativeFunction.create(mut vm, realm, realm.function_prototype, fn [mut callback, retainer] (mut vm VM) !Value {
		callback.set_callable(FunctionObject(retainer))
		return Value.from_i32(7)
	}, 0, PropertyName.from_str('replaceCallback'), none)
	mut global := vm.get_global_object()
	global.define_direct_property(PropertyName.from_str('callback'), Value.from_object(callback), 7)
	global.define_direct_property(PropertyName.from_str('replaceCallback'), Value.from_object(replace.object), 7)
	assert map_eval(mut vm, 'var original=[1,9]; Object.defineProperty(original,"0", {get:replaceCallback}); original.map(callback).join() === "7,9"')!.as_bool()
	assert retainer.retained.len == 2
	assert retainer.retained[0][0].as_i32() == 7 && retainer.retained[0][1].as_i32() == 0
	assert retainer.retained[1][0].as_i32() == 9 && retainer.retained[1][1].as_i32() == 1
	assert retainer.retained[0][2] == retainer.retained[1][2]
	callback.set_callable(FunctionObject(original))
	assert map_eval(mut vm, 'original.forEach(callback) === undefined')!.as_bool()
	assert retainer.retained.len == 4
	assert retainer.retained[2][0].as_i32() == 7 && retainer.retained[2][1].as_i32() == 0
	assert retainer.retained[3][0].as_i32() == 9 && retainer.retained[3][1].as_i32() == 1
	assert retainer.retained[2][2] == retainer.retained[0][2]
}

fn test_map_executes_persisted_native_code_in_a_fresh_vm_without_a_compiler() {
	directory := os.join_path(os.temp_dir(), 'vox-map-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' })!
		vm.diagnose_native_code(true)!
		assert map_eval(mut vm, 'function transform(v){return v*2}var a=[21].map(transform);a[0]===42')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		if visit == 1 { assert stats.cache_hits == 2 && stats.compiler_invocations == 0 && activity.entries >= 2 }
		vm.close_native_code()!
	}
}
