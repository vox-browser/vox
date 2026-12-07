// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import platform
import rand

$if gcboehm ? {
	fn C.GC_gcollect()
}

fn for_in_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'for-in.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 })
}

fn test_for_in_preserves_own_key_order_and_prototype_shadowing_without_value_getters() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert for_in_eval(mut vm, 'var p={inherited:1,hidden:2,a:3};var o=Object.create(p);o.b=4;o[2]=5;o[1]=6;o.a=7;Object.defineProperty(o,"hidden",{value:8});o[Symbol("skip")]=9;var keys="";for(var k in o){keys+=k+","};keys')!.as_string().str() == '1,2,b,a,inherited,'
	assert for_in_eval(mut vm, 'var calls=0;Object.defineProperty(o,"live",{enumerable:true,get:function(){calls++;throw 42}});var found=false;for(var k in o){if(k==="live")found=true};found+":"+calls+":"+typeof k')!.as_string().str() == 'true:0:string'
}

fn test_for_in_snapshots_names_skips_deletions_and_does_not_add_new_names() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert for_in_eval(mut vm, 'var o={first:1,last:2};var visited="";for(var k in o){visited+=k+",";delete o.last;o.added=3};visited')!.as_string().str() == 'first,'
	assert for_in_eval(mut vm, 'var p={inherited:1};var child=Object.create(p);child.own=2;var names="";for(var k in child){names+=k+",";delete p.inherited};names')!.as_string().str() == 'own,'
	assert for_in_eval(mut vm, 'var a=[];for(var k in [1,,3]){a.push(k)};a.join(",")')!.as_string().str() == '0,2'
}

fn test_for_in_keeps_distinct_names_with_the_same_hash() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	key := PropertyName.from_str('shared')
	mut prototype := Object.create(vm.realm(), none)
	prototype.define_direct_property(key, Value.from_i32(1), attribute_enumerable)
	mut object := Object.create(vm.realm(), prototype)
	object.define_direct_property(key, Value.from_i32(2), attribute_enumerable)
	mut iterator := create_property_name_iterator(mut vm, Value.from_object(object))!
	// Seed a different name in the hashed bucket to exercise both the collision
	// and the duplicate check when the iterator reaches the prototype.
	mut maps := &PropertyNameVisitedMaps{}
	maps.names[property_lookup_hash(key)] = PropertyName.from_str('distinct')
	iterator.large = maps
	first := iterator.next(mut vm)!
	assert !first.done && first.value.as_string().str() == 'shared'
	assert iterator.next(mut vm)!.done
}

fn test_for_in_var_hoisting_primitive_wrapping_nullish_and_assignment_targets() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert for_in_eval(mut vm, 'function f(){var before=typeof key;for(var key in {a:1,b:2}){};return before+":"+key};f()')!.as_string().str() == 'undefined:b'
	assert for_in_eval(mut vm, 'var key=42;for(var key in null){};for(var key in undefined){};key')!.as_double() == 42
	assert for_in_eval(mut vm, 'var out="";for(var k in "ab"){out+=k};for(var k in 42){out+="bad"};out')!.as_string().str() == '01'
	assert for_in_eval(mut vm, 'var holder={};var count=0;for(holder[count++] in {x:1,y:2}){};holder[0]+holder[1]+":"+count')!.as_string().str() == 'xy:2'
	assert for_in_eval(mut vm, 'var x=1;for(var x=42 in null){};x')!.as_double() == 42
}

fn test_for_in_lexical_tdz_constants_and_distinct_closure_environments() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert for_in_eval(mut vm, 'var callbacks=[];for(let key in {a:1,b:2,c:3}){callbacks.push(function(){return key})};callbacks[0]()+callbacks[1]()+callbacks[2]()+":"+typeof key')!.as_string().str() == 'abc:undefined'
	assert for_in_eval(mut vm, 'var lengths=0;for(const {length:n} in {aa:1,bbbb:2}){lengths+=n};lengths')!.as_double() == 6
	assert for_in_eval(mut vm, 'var outside=42;var caught=false;try{for(let outside in outside){}}catch(e){caught=e instanceof ReferenceError};outside+":"+caught')!.as_string().str() == '42:true'
	assert for_in_eval(mut vm, 'var immutable=false;try{for(const k in {a:1}){k="b"}}catch(e){immutable=e instanceof TypeError};immutable')!.as_bool()
}

fn test_for_in_break_continue_return_and_errors_restore_enclosing_scopes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert for_in_eval(mut vm, 'var seen="";for(let k in {a:1,b:2,c:3,d:4}){let local=k;if(k==="a")continue;if(k==="c")break;seen+=local};seen+":"+typeof local+":"+typeof k')!.as_string().str() == 'b:undefined:undefined'
	assert for_in_eval(mut vm, 'function first(){for(const k in {answer:42}){return k};return "missing"};first()')!.as_string().str() == 'answer'
	assert for_in_eval(mut vm, 'var outer="safe";try{for(let outer in {a:1}){let inner=1;throw outer}}catch(e){outer+=e};outer+":"+typeof inner')!.as_string().str() == 'safea:undefined'
	assert for_in_eval(mut vm, 'var nested="";for(let a in {x:1,y:2}){for(let b in {a:1,b:2}){if(b==="a")continue;nested+=a+b}};nested')!.as_string().str() == 'xbyb'
}

fn test_for_in_module_lexical_bindings_and_live_export_updates() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut record := SourceTextModule.parse('export let result="";for(const k in {a:1,b:2}){result+=k}', vm.realm(), 'for-in.mjs', unsafe { nil })!
	record.link(mut vm)!
	assert record.evaluate(mut vm)!.promise.state == .fulfilled
	assert record.export_value(mut vm, utf16_string('result'))!.as_string().str() == 'ab'
}

fn test_for_in_enumeration_consumes_shared_budget_and_invalid_targets_are_rejected() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut object := Object.create(vm.realm(), none)
	for index in 0 .. 200 {
		object.define_direct_property(PropertyName.from_number(u32(index)), Value.from_i32(1), attribute_enumerable)
	}
	mut global := vm.realm().global_object_record()
	global.define_direct_property(PropertyName.from_str('many'), Value.from_object(object), 0)
	mut script := Script.parse('for(var k in many){}', vm.realm(), 'for-in-budget.js', unsafe { nil })!
	vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 20 }) or {
		assert thrown_value(err).as_object().error_message()?.contains('instruction budget')
		assert for_in_eval(mut vm, '6*7')!.as_double() == 42
		mut executable := script.compile(mut vm)!
		for mut instruction in executable.instructions {
			if instruction.op == .property_name_iterator_next {
				instruction.target = executable.bytecode_length
				break
			}
		}
		executable.validate(0) or {
			assert err.msg().contains('Jump target out of range')
			return
		}
		assert false, 'Iterator exit target must be validated'
		return
	}
	assert false, 'for-in enumeration must share the caller budget'
}

fn test_for_in_skips_empty_ordinary_prototypes_and_backfills_shadowed_names() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	// The receiver level defers its names while Object.prototype is empty;
	// adding prototype properties mid-loop must still respect shadowing.
	assert for_in_eval(mut vm, 'var p={};var o=Object.create(p);o.a=1;o.b=2;var out=[];for(var k in o){out.push(k);if(k==="a"){p.a=9;p.c=3}};out.join()')!.as_string().str() == 'a,b,c'
	// A receiver key deleted before it is reached does not shadow the prototype.
	assert for_in_eval(mut vm, 'var p2={x:5};var o2=Object.create(p2);o2.a=1;o2.x=2;var out2=[];for(var k in o2){out2.push(k+(k==="x"?o2[k]:""));if(k==="a")delete o2.x};out2.join()')!.as_string().str() == 'a,x5'
	assert for_in_eval(mut vm, 'Object.prototype.inherited=1;var out3=[];for(var k in {own:1})out3.push(k);delete Object.prototype.inherited;out3.join()')!.as_string().str() == 'own,inherited'
	assert for_in_eval(mut vm, 'var big={};for(var i=0;i<80;i++)big["k"+i]=i;var proto={k3:1,extra:2};Object.setPrototypeOf(big,proto);var n=0,last;for(var k in big){n++;last=k};n+":"+last')!.as_string().str() == '81:extra'
	assert for_in_eval(mut vm, 'var out4=[];for(var k in "ab")out4.push(k);for(var k in 5)out4.push(k);for(var k in {})out4.push(k);out4.join()')!.as_string().str() == '0,1'
	assert for_in_eval(mut vm, 'class A{m(){}};class B extends A{constructor(){super();this.f=1}};var out5=[];for(var k in new B())out5.push(k);out5.join()')!.as_string().str() == 'f'
}

fn test_compiled_for_in_checks_live_slots_and_preserves_exotic_traps() {
	directory := os.join_path(os.vtmp_dir(), 'vox-native-for-in-${rand.uuid_v4()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('
		function enumerate(object, onKey) {
			let keys = "";
			for (const key in object) {
				keys += key + ",";
				if (onKey && onKey(key)) break;
			}
			return keys;
		}
		var order = {name: 1, 20: 1, 1: 1, last: 1};
		var ordered = enumerate(order);
		var prototype = {hide: 1, drop: 1};
		var object = {first: 1, hide: 1, drop: 2, move: 1};
		Object.setPrototypeOf(object, prototype);
		var changed = enumerate(object, key => {
			if (key !== "first") return;
			Object.defineProperty(object, "hide", {enumerable: false});
			delete object.drop;
			delete object.move;
			object.newKey = 1;
			object.move = 2;
		});
		var log = "";
		var marker = {};
		var proxy = new Proxy({first: 1, last: 1}, {
			ownKeys() { log += "keys;"; return ["first", "last"]; },
			getOwnPropertyDescriptor(target, key) {
				log += key + ";";
				if (key === "last") throw marker;
				return Reflect.getOwnPropertyDescriptor(target, key);
			}
		});
		var early = enumerate(proxy, () => true);
		var caught = false;
		try { enumerate(proxy); } catch (error) { caught = error === marker; }
		ordered === "1,20,name,last," && changed === "first,move,drop,"
			&& early === "first," && caught && log === "keys;first;keys;first;last;"
			&& enumerate([1,,3]) === "0,2,";
	', vm.realm(), 'native-for-in-live-keys.js', unsafe { nil })!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_bool()
	interpreted := vm.diagnose_native_code(false)!
	assert interpreted.direct_for_in_own_keys == if direct_for_in_own_keys { u64(8) } else { u64(0) }
	assert (interpreted.borrowed_for_in_shape_snapshots > 0) == borrow_for_in_shape_keys
	mut tier := vm.native_tier or { panic('Missing native tier') }
	selected := tier.observed.filter(it.name.str() == 'enumerate')
	assert selected.len == 1
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	tier.set_native_entry(selected[0], compiled.entries[0])
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 5
	assert activity.direct_for_in_own_keys == interpreted.direct_for_in_own_keys
	assert activity.borrowed_for_in_shape_snapshots == interpreted.borrowed_for_in_shape_snapshots
}

fn test_for_in_shape_snapshot_retains_order_and_uses_live_descriptor_changes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert for_in_eval(mut vm, '
		var proto = {};
		Object.defineProperty(proto, "a", {value: 4, configurable: true});
		var object = {a: 1, b: 2, c: 3};
		Object.setPrototypeOf(object, proto);
		var names = [];
		for (var key in object) {
			names.push(key);
			if (key !== "a") continue;
			Object.defineProperty(object, "b", {enumerable: false});
			Object.defineProperty(proto, "a", {enumerable: true});
			proto.last = 4;
			object.extra = 5;
		}
		names.join(",")
	')!.as_string().str() == 'a,c,last'
}

@[noinline]
fn begin_for_in_before_dictionary_conversion(mut vm VM) !&PropertyNameIterator {
	entered := platform.js_heap_enter()
	defer { platform.js_heap_leave(entered) }
	mut object := Object.create(vm.realm(), none)
	attributes := attribute_enumerable | attribute_configurable
	for key in ['first', 'deleted', 'last'] {
		object.define_direct_property(PropertyName.from_str(key), js_undefined(), attributes)
	}
	mut iterator := create_property_name_iterator(mut vm, Value.from_object(object))!
	assert iterator.next(mut vm)!.value.as_string().str() == 'first'
	assert (iterator.properties.shape != unsafe { nil }) == borrow_for_in_shape_keys
	assert object.delete_checked(mut vm, PropertyName.from_str('deleted'))!
	assert object.property_shape == unsafe { nil }
	object.define_direct_property(PropertyName.from_str('added'), js_undefined(), attributes)
	return iterator
}

fn test_for_in_shape_snapshot_outlives_dictionary_conversion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut iterator := begin_for_in_before_dictionary_conversion(mut vm)!
	$if gcboehm ? { C.GC_gcollect() }
	$if vox_js_heap ? { platform.js_heap_collect() }
	assert iterator.next(mut vm)!.value.as_string().str() == 'last'
	assert iterator.next(mut vm)!.done
}
