// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

fn test_map_bucket_collisions_preserve_distinct_keys_and_iterator_order() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, '
		var m=new Map(), tiny=Number.MIN_VALUE;
		m.set(undefined,7).set(tiny,8);
		var iterator=m.keys();
		var first=iterator.next().value===undefined;
		var tail=m.delete(undefined)&&m.size===1&&m.get(tiny)===8;
		m.set(undefined,9);
		var head=m.delete(undefined)&&m.get(tiny)===8;
		var remaining=iterator.next().value===tiny&&iterator.next().done;
		first&&tail&&head&&remaining&&m.delete(tiny)&&m.size===0;
	')!.as_bool()
}

fn test_keyed_collection_builds_its_index_from_live_entries() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	mut collection := &KeyedCollection{object: Object.create(vm.realm(), none), is_map: true}
	tiny := Value.from_f64(5e-324)
	collection.put(mut vm, js_undefined(), Value.from_i32(1))
	collection.put(mut vm, tiny, Value.from_i32(2))
	collection.put(mut vm, Value.from_i32(3), Value.from_i32(3))
	assert collection.remove(Value.from_i32(3))
	for i in 3 .. keyed_collection_index_threshold - 1 {
		collection.put(mut vm, Value.from_i32(i32(i + 1)), Value.from_i32(i32(i)))
	}
	assert collection.entries.len == keyed_collection_index_threshold - 1
	assert (collection.bucket_head(keyed_collection_hash(js_undefined())) == 0) == defer_keyed_collection_index
	assert collection.find(js_undefined()) == 0 && collection.find(tiny) == 1
	assert collection.find(Value.from_i32(3)) == -1
	collection.put(mut vm, Value.from_i32(10), Value.from_i32(12))
	assert collection.bucket_head(keyed_collection_hash(js_undefined())) > 0
	assert collection.find(js_undefined()) == 0 && collection.find(tiny) == 1
	assert collection.remove(tiny) && collection.find(js_undefined()) == 0
	assert collection.find(Value.from_i32(3)) == -1
	activity := vm.diagnose_native_code(false)!
	assert activity.linear_keyed_collection_puts == if defer_keyed_collection_index { u64(keyed_collection_index_threshold) } else { u64(0) }
	assert activity.keyed_collection_index_builds == if defer_keyed_collection_index { u64(1) } else { u64(0) }
	assert activity.compact_keyed_collection_indexes == if use_compact_keyed_collection_index { u64(1) } else { u64(0) }
}

fn test_set_iterator_spans_clear_and_index_creation() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, '
		var s=new Set([NaN,-0,2]), iterator=s.values();
		var started=Number.isNaN(iterator.next().value);
		s.clear();
		for (var i=3;i<=10;i++) s.add(i);
		s.add(4);
		var removed=s.delete(8), seen=[];
		for (var value of iterator) seen.push(value);
		started && removed && s.size===7 && !s.has(NaN) && !s.has(0)
			&& seen.join(",")==="3,4,5,6,7,9,10";
	')!.as_bool()
}

fn test_map_string_hints_check_live_entries_and_preserve_string_equality() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut collection := &KeyedCollection{object: Object.create(vm.realm(), none), is_map: true}
	name := 'a long Map key, including Vöx'
	key := Value.from_string(&PrimitiveString{utf16: utf16_string(name)})
	equal := Value.from_string(&PrimitiveString{utf16: utf16_string(name)})
	other := Value.from_string(&PrimitiveString{utf16: utf16_string('another long Map key')})
	assert key.bits != equal.bits
	collection.put(mut vm, key, Value.from_i32(1))
	if use_keyed_string_hints {
		assert collection.string_hints.links[keyed_string_hint_slot(key)] == 1
	}
	collection.put(mut vm, other, Value.from_i32(2))
	if use_keyed_string_hints {
		collection.string_hints.links[keyed_string_hint_slot(key)] = 2
	}
	assert collection.find(key) == 0
	assert collection.find(equal) == 0
	assert collection.remove(key)
	if use_keyed_string_hints {
		collection.string_hints.links[keyed_string_hint_slot(key)] = 1
	}
	assert collection.find(key) == -1
	collection.put(mut vm, equal, Value.from_i32(3))
	assert collection.find(key) == 2
	assert collection.find(other) == 1
	collection.clear()
	assert collection.find(equal) == -1
	assert collection.find(other) == -1
}

fn test_map_reuses_a_matching_string_query_until_its_entry_is_removed() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut collection := &KeyedCollection{object: Object.create(vm.realm(), none), is_map: true}
	mut units := utf16('a long Map query')
	units << [u16(0), u16(0xd800)]
	key := Value.from_string(&PrimitiveString{utf16: utf16_string_from_code_units(units)})
	query := Value.from_string(&PrimitiveString{utf16: utf16_string_from_code_units(units)})
	units[units.len - 1] = 0xd801
	missing := Value.from_string(&PrimitiveString{utf16: utf16_string_from_code_units(units)})
	assert key.bits != query.bits
	for index in 0 .. keyed_collection_index_threshold {
		collection.put(mut vm, Value.from_i32(i32(index)), js_undefined())
	}
	collection.put(mut vm, key, Value.from_i32(7))
	assert collection.find(query) == keyed_collection_index_threshold
	assert collection.find(query) == keyed_collection_index_threshold
	if use_keyed_string_hints && use_keyed_string_query_cache {
		assert voidptr(collection.string_hints.last_query) == voidptr(query.as_string())
		assert collection.string_hints.last_query_link == keyed_collection_index_threshold + 1
	}
	assert collection.find(missing) == -1
	assert collection.find(missing) == -1
	if use_keyed_string_hints && use_keyed_string_query_cache {
		assert voidptr(collection.string_hints.last_query) == voidptr(query.as_string())
		assert collection.string_hints.last_query_link == keyed_collection_index_threshold + 1
	}
	collection.put(mut vm, query, Value.from_i32(9))
	assert collection.entries[collection.find(query)].value.as_i32() == 9
	assert collection.remove(query)
	if use_keyed_string_hints {
		assert collection.string_hints.last_query == unsafe { nil }
	}
	assert collection.find(query) == -1
	collection.put(mut vm, key, Value.from_i32(8))
	assert collection.find(query) == keyed_collection_index_threshold + 1
	collection.clear()
	if use_keyed_string_hints {
		assert collection.string_hints.last_query == unsafe { nil }
	}
	assert collection.find(query) == -1
}

fn test_keyed_iterator_steps_keep_the_captured_method_and_receiver_brand() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, '
		var map = new Map([[1, 2], [3, 4]]);
		var iterator = map.values(), parent = Object.getPrototypeOf(iterator), next = parent.next;
		var wrong = new Set([9]).values(), caught = false, seen = [];
		wrong.next = next;
		try { for (var value of wrong) {} } catch (reason) { caught = reason instanceof TypeError; }
		for (var value of iterator) {
			seen.push(value);
			parent.next = function () { return {value: 7, done: true}; };
		}
		var publicResult = map.values().next();
		parent.next = next;
		caught && seen.join(",") === "2,4" && publicResult.value === 7 && publicResult.done;
	')!.as_bool()
}

fn map_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'map.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 100000 }) or {
		if is_throw_completion(err) { return error(thrown_value(err).as_object().error_message() or { thrown_value(err).str() }) }
		return err
	}
}

fn test_map_same_value_zero_distinct_key_types_and_object_identity() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var a={},b={};a.toString=function(){throw 1};var m=new Map([[NaN,1],[NaN,2],[-0,3],[0,4],[a,5],[b,6],["0",7],[undefined,8]]);m.size===6&&m.get(NaN)===2&&m.get(-0)===4&&m.get(a)===5&&m.get(b)===6&&m.get("0")===7&&m.get(undefined)===8&&m.get(null)===undefined&&m.set(null,9)===m&&m.has(null)&&m.delete(b)&&!m.delete(b)')!.as_bool()
	assert map_eval(mut vm, '1/m.keys().next().value!==-Infinity&&new Map(null).size===0&&Object.prototype.toString.call(m)==="[object Map]"')!.as_bool()
	assert map_eval(mut vm, 'var x=Symbol("x"),y=Symbol("x");new Map([[x,1],[y,2],[1n,3],[1,4]]).size===4')!.as_bool()
}

fn test_map_iteration_live_updates_deletes_clear_and_permanent_exhaustion() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var m=new Map([[1,"a"],[2,"b"],[3,"c"]]);var i=m.entries();var out=i.next().value.join(":");m.delete(2);m.set(3,"C");m.set(4,"d");out+","+i.next().value.join(":")+","+i.next().value.join(":")')!.as_string().str() == '1:a,3:C,4:d'
	assert map_eval(mut vm, 'm.clear();m.set(5,"e");var next=i.next().value.join(":");var done=i.next().done;m.set(6,"f");next==="5:e"&&done&&i.next().done')!.as_bool()
	assert map_eval(mut vm, 'm.entries===m[Symbol.iterator]&&m.keys().next().value===5&&m.values().next().value==="e"')!.as_bool()
}

fn test_map_callback_mutations_and_brand_checks() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var m=new Map([[1,"a"],[2,"b"]]),ctx={},out="";m.forEach(function(v,k,self){if(self!==m||this!==ctx)throw 1;out+=k+v;if(k===1){m.delete(2);m.set(3,"c")}},ctx);out')!.as_string().str() == '1a3c'
	assert map_eval(mut vm, 'var caught=false;try{Map.prototype.has.call(new Set(),1)}catch(e){caught=e instanceof TypeError};caught&&Map[Symbol.species]===Map')!.as_bool()
	assert map_eval(mut vm, 'var caught=false;try{Map()}catch(e){caught=e instanceof TypeError};caught')!.as_bool()
}

fn test_map_iterable_constructor_closes_for_bad_entries_getters_and_adder_errors() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert map_eval(mut vm, 'var original=Map.prototype.set,closed=0,reason={},source={};source[Symbol.iterator]=function(){return {next:function(){return {value:1}},return:function(){closed++;return {}}}};var caught=false;try{new Map(source)}catch(e){caught=e instanceof TypeError};caught&&closed===1')!.as_bool()
	assert map_eval(mut vm, 'closed=0;var entry={};Object.defineProperty(entry,"0",{get:function(){throw reason}});source[Symbol.iterator]=function(){return {next:function(){return {value:entry}},return:function(){closed++;throw 99}}};try{new Map(source)}catch(e){caught=e===reason};caught&&closed===1')!.as_bool()
	assert map_eval(mut vm, 'closed=0;source[Symbol.iterator]=function(){return {next:function(){return {value:[1,2]}},return:function(){closed++;return {}}}};Map.prototype.set=function(){throw reason};try{new Map(source)}catch(e){caught=e===reason};Map.prototype.set=original;caught&&closed===1')!.as_bool()
	assert map_eval(mut vm, 'closed=0;source[Symbol.iterator]=function(){return {next:function(){throw reason},return:function(){closed++;return {}}}};try{new Map(source)}catch(e){caught=e===reason};caught&&closed===0')!.as_bool()
}

fn test_collections_execute_through_persisted_native_code_in_a_fresh_realm() {
	temporary := os.getenv_opt('TMPDIR') or { os.temp_dir() }
	directory := os.join_path(temporary, 'vox-collections-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source := 'var total=0;var keys=new Set([1,2,2,3]);var values=new Map();keys.forEach(function(key){values.set(key,key*2)});values.forEach(function(v,k){total+=v+k});total'
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.enable_native_code_cache(directory, if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' })!
		vm.diagnose_native_code(true)!
		assert map_eval(mut vm, source)!.as_double() == 18
		activity := vm.diagnose_native_code(false)!
		stats := vm.flush_native_code_cache()!
		if visit == 1 {
			assert activity.entries >= 7 && activity.slow_steps > 0
			assert stats.cache_hits == 3 && stats.compiler_invocations == 0
		}
		vm.close_native_code()!
	}
}

fn test_keyed_steps_follow_live_entries_and_captured_next_method() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	mut keys := map_eval(mut vm, 'var m=new Map();m.set(undefined,1).set(2,3);m.keys()')!.as_object()
	mut record := get_iterator_direct(mut vm, keys)!
	first := iterator_step_value(mut vm, mut record)!
	assert !first.done && first.value.is_undefined()
	keys.define_direct_property(iterator_next_key, js_undefined(), attribute_configurable)
	_ = map_eval(mut vm, 'm.delete(2);m.set(4,5)')!
	assert iterator_step_value(mut vm, mut record)!.value.as_double() == 4
	assert iterator_step_value(mut vm, mut record)!.done
	_ = map_eval(mut vm, 'm.set(6,7)')!
	assert iterator_step_value(mut vm, mut record)!.done
	assert record.done
	activity := vm.diagnose_native_code(false)!
	assert activity.keyed_iterator_frame_elisions == if keyed_iterator_without_frame && direct_iterator_value_steps { u64(3) } else { u64(0) }
	assert map_eval(mut vm, '
		var a=[],s=new Set();s.add(8).add(9);
		for(var x of m.values())a.push(x);
		for(var y of s)a.push(y);
		for(var z of m.entries())a.push(z[1]);
		var i=m.keys();i.next=()=>({done:true});
		for(var k of i)a.push(k);
		a.join()==="1,5,7,8,9,1,5,7"
	')!.as_bool()
}

fn test_keyed_steps_preserve_brand_and_stack_failures_before_advancing() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	keys := map_eval(mut vm, 'var m=new Map();m.set(1,2);m.keys()')!.as_object()
	mut record := get_iterator_direct(mut vm, keys)!
	mut stack := vm.interpreter_stack()
	limit := stack.limit
	stack.limit = stack.top_ + frame_size_in_bytes(0) - 1
	if _ := iterator_step_value(mut vm, mut record) {
		assert false, 'expected stack exhaustion'
	} else {
		assert is_throw_completion(err)
	}
	stack.limit = limit
	assert record.done
	assert iterator_step_value(mut vm, mut record)!.value.as_double() == 1
	assert map_eval(mut vm, '
		var s=new Set(),i=m.keys(),caught=false;
		i.next=s.values().next;
		try{for(var k of i){}}catch(e){caught=e instanceof TypeError}
		caught
	')!.as_bool()
}

fn test_keyed_steps_charge_each_visited_slot_and_keep_the_cursor_on_budget_failure() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	keys := map_eval(mut vm, 'var s=new Set();s.add(1).add(2).add(3);s.delete(2);s.values()')!.as_object()
	mut record := get_iterator_direct(mut vm, keys)!
	vm.instruction_budget_active = true
	vm.instruction_budget = 2
	assert iterator_step_value(mut vm, mut record)!.value.as_double() == 1
	assert vm.instruction_budget == 1
	if _ := iterator_step_value(mut vm, mut record) {
		assert false, 'expected budget exhaustion after the deleted entry'
	} else {
		assert thrown_value(err).as_object().error_message()? == 'LibJS instruction budget exceeded'
	}
	assert record.done && vm.instruction_budget == 0
	vm.instruction_budget = 1
	assert iterator_step_value(mut vm, mut record)!.value.as_double() == 3
	assert vm.instruction_budget == 0
	assert iterator_step_value(mut vm, mut record)!.done
}

fn test_iterator_dispatch_keeps_the_captured_method_per_record() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut keys := map_eval(mut vm, 'var m=new Map([[1,2],[3,4]]);m.keys()')!.as_object()
	mut first := get_iterator_direct(mut vm, keys)!
	assert !iterator_step(mut vm, mut first)!.done
	assert (first.captured_step != unsafe { nil }) == (capture_native_step && use_native_iterator_steps())
	// A second acquisition sees the replacement, while the first record
	// keeps advancing through the live Map with its original method.
	replacement := map_eval(mut vm, '(()=>({done:true}))')!
	keys.define_direct_property(iterator_next_key, replacement, attribute_configurable)
	mut second := get_iterator_direct(mut vm, keys)!
	assert iterator_step_value(mut vm, mut second)!.done
	assert second.captured_step == unsafe { nil }
	_ = map_eval(mut vm, 'm.delete(3);m.set(5,6)')!
	assert iterator_step_value(mut vm, mut first)!.value.as_double() == 5
	assert iterator_step_value(mut vm, mut first)!.done
}

fn test_captured_iterator_dispatch_observes_host_callable_replacement() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	keys := map_eval(mut vm, 'new Map([[1,2],[3,4]]).keys()')!.as_object()
	mut record := get_iterator_direct(mut vm, keys)!
	assert iterator_step_value(mut vm, mut record)!.value.as_double() == 1
	mut method := record.next_method.as_object()
	replacement := map_eval(mut vm, '(()=>({value:42,done:false}))')!.as_object()
	method.set_callable(replacement.callable() or { panic('missing callable') })
	assert iterator_step_value(mut vm, mut record)!.value.as_double() == 42
}
