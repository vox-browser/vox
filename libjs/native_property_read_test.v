module libjs

import os
import rand

fn property_native_run(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'native-property.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100000})
}

fn test_native_property_reads_reuse_a_position_across_calls_and_check_the_live_key() {
	directory := os.join_path(os.temp_dir(), 'vox-native-property-hints-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert property_native_run(mut vm, 'function read(o,k){return o[k]} read({x:42},"x")')!.as_double() == 42
	vm.compile_native_code(directory, '/usr/bin/clang', 1)!
	vm.diagnose_native_code(true)!
	_ = diagnose_property_hints_for_testing(true)
	defer { _ = diagnose_property_hints_for_testing(false) }
	assert property_native_run(mut vm, 'var o={a:1,b:2,x:42}; var total=0; for(var i=0;i<30;i++) total+=read(o,"x"); total+read({x:1,b:2,a:3},"a")')!.as_double() == 1263
	assert vm.diagnose_native_code(false)!.specialized_object_property_steps == 31
	assert diagnose_property_hints_for_testing(false) >= 29
}

fn test_native_property_plans_keep_live_keys_receivers_exotics_and_unwinding() {
	defer { set_native_property_reads_for_testing(true) }
	set_native_indices_for_testing(false)
	defer { set_native_indices_for_testing(true) }
	cache := os.join_path(os.temp_dir(), 'vox-property-native-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	property_native_run(mut vm, 'function read(o,k){return o[k]}function fail(o,k){try{return read(o,k)}catch(e){return e}finally{done++}}var done=0;read({x:1},"x");fail({x:1},"x")')!
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	mut activities := []NativeCodeActivity{}
	for enabled in [false, true] {
		set_native_property_reads_for_testing(enabled)
		vm.diagnose_native_code(true)!
		for source in [
			'var o={x:1};read(o,"x")===1&&(o.x=42,read(o,"x")===42)',
			'var p={get x(){return this.y}};var o=Object.create(p);o.y=42;read(o,"x")===42',
			'var s=Symbol();var o={};o[s]=42;read(o,s)===42',
			'var log="";var key={toString(){log+="k";return "x"}};var o={get x(){log+="g";return 42}};read(o,key)===42&&log==="kg"',
			'var n=0;var key={toString(){n++;throw 7}};fail(null,key);n===0&&fail({},key)===7&&n===1',
			'var before=done;fail({get x(){throw 42}},"x")===42&&done===before+1',
			'var o={x:42};var p=new Proxy(o,{get(t,k,r){return Reflect.get(t,k,r)}});read(p,"x")===42',
			'read("😀x",0)==="\\ud83d"&&read("abc","length")===3&&read([1,42],1)===42',
			'var a=new Uint8Array(2);a[1]=42;read(a,1)===42',
			'var o={get x(){return read({y:42},"y")}};read(o,"x")===42',
		] { assert property_native_run(mut vm, source)!.to_boolean(), source }
		activity := vm.diagnose_native_code(false)!
		assert (activity.specialized_property_steps > 0) == enabled
		assert (activity.specialized_object_property_steps > 0) == enabled
		assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
		assert vm.interpreter_stack().native_depth == 0
		activities << activity
	}
	assert activities[0].fast_steps == activities[1].fast_steps
	assert activities[0].slow_steps == activities[1].slow_steps
	assert activities[0].direct_slow_steps == activities[1].direct_slow_steps
}

fn test_native_property_plan_preserves_exact_budget() {
	defer { set_native_property_reads_for_testing(true) }
	mut results_by_mode := [][]string{}
	for mode in 0 .. 3 {
		set_native_property_reads_for_testing(mode == 2)
		cache := os.join_path(os.temp_dir(), 'vox-property-budget-' + rand.uuid_v4())
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut script := Script.parse('function read(o,k){return o[k]}function use(o){try{return read(o,"x")}finally{}}use({get x(){return read({y:42},"y")}})', vm.realm(), 'property-budget.js', unsafe { nil })!
		assert vm.run(mut script)!.as_double() == 42
		vm.compile_native_code(cache, '/usr/bin/clang', 1)!
		vm.use_native_code(mode != 0)!
		mut results := []string{}
		for budget in 1 .. 120 {
			if value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(budget)}) {
				results << value.str()
			} else {
				assert is_throw_completion(err)
				results << thrown_value(err).as_object().error_message() or { '' }
			}
			assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
			assert vm.interpreter_stack().native_depth == 0 && !vm.instruction_budget_active
		}
		results_by_mode << results
		vm.close_native_code()!
		os.rmdir_all(cache)!
	}
	assert results_by_mode[0] == results_by_mode[1] && results_by_mode[1] == results_by_mode[2]
}

fn test_native_property_plan_rejects_argument_and_invalid_write_slots() {
	executable := &Executable{registers_and_locals_count: 8, constants: [Value.from_i32(1)]}
	valid := Instruction{op: .get_property, lhs: Operand.register(1), rhs: Operand.constant(0), dst: Operand.register(2)}
	assert native_property_plan(valid, executable, 0)? != ''
	for instruction in [
		Instruction{...valid, lhs: Operand.argument(0)},
		Instruction{...valid, dst: Operand.constant(0)},
		Instruction{...valid, lhs: Operand.register(8)},
	] {
		if _ := native_property_plan(instruction, executable, 0) { assert false }
	}
}

fn test_bulk_property_plans_share_dispatch_and_keep_throw_and_budget_targets() {
	set_native_indices_for_testing(false)
	defer { set_native_indices_for_testing(true) }
	directory := os.join_path(os.temp_dir(), 'vox-bulk-property-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('function readPair(left,right) { try {return left.x+right.y} catch(e) {return e} }
		readPair({x:40},{y:2})===42 &&
		readPair({x:40},{get y(){throw 7}})===7 &&
		readPair({get x(){throw 9}},{y:2})===9', vm.realm(), 'bulk-property.js', unsafe { nil })!
	assert vm.run(mut script)!.to_boolean()
	mut tier := vm.native_tier or { panic('missing native tier') }
	selected := tier.observed
	assert selected.all(vm.has_compiler_validation(it, 0))
	assert native_property_callback(false) == voidptr(native_property_step)
	expected := if check_native_property_plans || checked_interpreter_operands {
		voidptr(native_property_step)
	} else {
		voidptr(native_owned_property_step)
	}
	assert native_property_callback(true) == expected
	source, _ := native_source(selected, true)!
	plans := if use_native_word_literals() { 'plans.values' } else { 'plans' }
	if use_native_combined_helpers {
		assert source.contains('combined_helper_steps(state,slow,property,${plans},helper_routes,&next)')
		assert source.contains('&& helper_routes[next]) goto fallback;')
		assert !source.contains('selected_plan=${plans}[1]; goto property_dispatch;')
	} else {
		assert source.contains('selected_plan=${plans}[1]; goto property_dispatch;')
	}
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	for index, executable in selected { tier.set_native_entry(executable, compiled.entries[index]) }

	mut modes := [][]string{}
	for enabled in [false, true] {
		vm.use_native_code(enabled)!
		vm.diagnose_native_code(true)!
		assert vm.run(mut script)!.to_boolean()
		mut results := []string{}
		for budget in 1 .. 120 {
			if value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(budget)}) {
				results << value.str()
			} else {
				assert is_throw_completion(err)
				results << thrown_value(err).as_object().error_message() or { '' }
			}
			assert vm.interpreter_stack().native_depth == 0 && !vm.instruction_budget_active
		}
		assert (vm.diagnose_native_code(false)!.specialized_property_steps >= 5) == enabled
		modes << results
	}
	assert modes[0] == modes[1]
}

fn test_native_object_string_reads_respect_conversion_and_reference_controls() {
	defer {
		set_primitive_property_keys_for_testing(true)
		set_compact_reference_reads_for_testing(true)
	}
	cache := os.join_path(os.temp_dir(), 'vox-property-controls-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	property_native_run(mut vm, 'function read(o,k){return o[k]}read({x:42},"x")')!
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for keys in [false, true] {
		for references in [false, true] {
			set_primitive_property_keys_for_testing(keys)
			set_compact_reference_reads_for_testing(references)
			vm.diagnose_native_code(true)!
			assert property_native_run(mut vm, 'read({get x(){return 42}},"x")')!.as_double() == 42
			activity := vm.diagnose_native_code(false)!
			assert activity.specialized_property_steps > 0
			assert (activity.specialized_object_property_steps > 0) == (keys && references)
		}
	}
}

fn test_compiled_shaped_string_reads_keep_live_keys_and_data_cells() {
	cache := os.join_path(os.temp_dir(), 'vox-native-shaped-string-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert property_native_run(mut vm, 'function read(o,k){return o[k]}read({x:42},"x")')!.as_double() == 42
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.diagnose_native_code(true)!
	assert property_native_run(mut vm, '
		var o={"résumé":40,"résumè":50};
		var first=read(o,"résumé")===40 && read(o,"résumé")===40;
		o["résumé"]=41;
		var current=read(o,"résumé")===41 && read(o,"résumè")===50;
		Object.defineProperty(o,"résumè",{get(){return this["résumé"]+1},configurable:true});
		var getter=read(o,"résumè")===42;
		Object.defineProperty(o,"résumè",{value:44,writable:true});
		var restored=read(o,"résumè")===44 && read(o,"résumè")===44;
		delete o["résumè"];
		Object.setPrototypeOf(o,{"résumè":43});
		var inherited=read(o,"résumè")===43;
		var special={x:0,"7":44,length:45,"":undefined};
		var other=read(special,"7")===44 && read(special,"length")===45 && read(special,"")===undefined;
		var proxy=new Proxy({x:46},{get(target,key){return target[key]+1}});
		var trapped=read(proxy,"x")===47;
		var f=function(){};
		var prototype=read(f,"prototype");
		first && current && getter && restored && inherited && other && trapped && prototype.constructor===f;
	')!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.specialized_object_property_steps == 13
	assert (activity.native_shaped_string_steps > 0) == (native_shaped_string_reads
		&& !check_native_property_plans && !checked_interpreter_operands && use_wide_property_hints()
		&& use_direct_property_reads())
	assert activity.native_direct_shaped_steps == if native_direct_property_operands {
		activity.native_shaped_string_steps
	} else {
		u64(0)
	}
}

fn test_compiled_inherited_shape_reads_check_shadowing_and_live_prototype() {
	cache := os.join_path(os.temp_dir(), 'vox-native-inherited-string-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert property_native_run(mut vm, 'function read(o,k){return o[k]}read({x:42},"x")')!.as_double() == 42
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	vm.diagnose_native_code(true)!
	assert property_native_run(mut vm, '
		var parent={inheritedMarker:40,"7":20};
		var o={__proto__:parent,a:1,b:2,c:3,d:4};
		var first=read(o,"inheritedMarker")===40 && read(o,"inheritedMarker")===40;
		parent.inheritedMarker=41;
		var updated=read(o,"inheritedMarker")===41;
		var sibling={__proto__:parent,a:1,b:2,c:3,d:4};
		o.inheritedMarker=42;
		var shadow=read(o,"inheritedMarker")===42 && read(sibling,"inheritedMarker")===41;
		var collision={__proto__:parent,inheritXdMarker:17,a:1,b:2,c:3};
		var collided=read(collision,"inheritedMarker")===41;
		Object.setPrototypeOf(sibling,{inheritedMarker:43});
		var changed=read(sibling,"inheritedMarker")===43;
		Object.defineProperty(Object.getPrototypeOf(sibling),"inheritedMarker",{get(){return this.b+42}});
		var getter=read(sibling,"inheritedMarker")===44;
		Object.setPrototypeOf(sibling,new Proxy({inheritedMarker:45},{get(target,key){return target[key]+1}}));
		var proxy=read(sibling,"inheritedMarker")===46;
		var indexed={__proto__:parent,"7":47,a:1,b:2,c:3};
		var numeric=read(o,"7")===20 && read(indexed,"7")===47;
		first && updated && shadow && collided && changed && getter && proxy && numeric;
	')!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries > 0
	assert (activity.native_shaped_inherited_hits > 0) == (native_shaped_inherited_reads
		&& native_shaped_string_reads && filter_shaped_string_lookups && !check_native_property_plans
		&& !checked_interpreter_operands && use_wide_property_hints() && use_direct_property_reads()
		&& use_native_dynamic_dispatch() && use_compact_reference_reads() && use_primitive_property_keys())
}

fn test_interpreted_shaped_string_reads_keep_live_keys_and_receivers() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	assert property_native_run(mut vm, '
		function read(o,k){return o[k]}
		var o={"résumé":40,"résumè":50};
		var first=read(o,"résumé")===40 && read(o,"résumé")===40;
		o["résumé"]=41;
		var current=read(o,"résumé")===41 && read(o,"résumè")===50;
		Object.defineProperty(o,"résumè",{get(){return this["résumé"]+1},configurable:true});
		var getter=read(o,"résumè")===42;
		Object.defineProperty(o,"résumè",{value:44,writable:true});
		var restored=read(o,"résumè")===44 && read(o,"résumè")===44;
		delete o["résumè"];
		Object.setPrototypeOf(o,{"résumè":43});
		var inherited=read(o,"résumè")===43;
		var special={x:0,"7":44,"07":45,"":undefined};
		var other=read(special,"7")===44 && read(special,"7")===44 && read(special,"07")===45 && read(special,"")===undefined;
		var proxy=new Proxy({x:46},{get(target,key){return target[key]+1}});
		var trapped=read(proxy,"x")===47;
		var calls=0;
		var coerced=read(o,{toString(){calls++;return "résumé"}})===41 && calls===1;
		var f=function(){};
		first && current && getter && restored && inherited && other && trapped && coerced && read(f,"prototype").constructor===f;
	')!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	assert (activity.interpreted_shaped_string_hits > 0) == (interpreted_shaped_string_reads
		&& !convert_constant_keys && use_wide_property_hints() && use_direct_property_reads())
}

fn test_inline_interpreted_shape_reads_check_shadowing_and_leave_getters_and_coercion_to_vm() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	assert property_native_run(mut vm, '
		function read(o,k){try{return o[k]}catch(e){return e}}
		var parent={inheritedMarker:40,"7":20};
		var object=Object.create(parent);
		var first=read(object,"inheritedMarker")===40 && read(object,"inheritedMarker")===40;
		parent.inheritedMarker=41;
		var updated=read(object,"inheritedMarker")===41;
		object.inheritedMarker=42;
		var shadow=read(object,"inheritedMarker")===42 && read(object,"inheritedMarker")===42;
		delete object.inheritedMarker;
		Object.setPrototypeOf(object,{inheritedMarker:43,"7":44});
		var changed=read(object,"inheritedMarker")===43 && read(object,"inheritedMarker")===43;
		var numeric=read(object,"7")===44 && read(object,"7")===44;
		var seen="";
		var key={toString(){seen+="k";return "inheritedMarker"}};
		Object.defineProperty(Object.getPrototypeOf(object),"inheritedMarker",{
			get(){seen+="g";throw this}
		});
		var caught=read(object,key)===object && seen==="kg";
		var proxy=new Proxy({inheritedMarker:45},{get(target,key){return target[key]+1}});
		first && updated && shadow && changed && numeric && caught && read(proxy,"inheritedMarker")===46;
	')!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	expected := inline_interpreted_shaped_reads && inline_interpreter_dispatch
		&& os.getenv('VOX_LIBJS_SLOW_CALLING_DISPATCH') == '' && interpreted_shaped_string_reads
		&& !convert_constant_keys && use_wide_property_hints() && use_direct_property_reads()
		&& use_compact_reference_reads() && use_primitive_property_keys()
	assert (activity.interpreted_shaped_inherited_hits > 0) == expected
	assert (activity.inline_interpreted_shaped_hits > activity.interpreted_shaped_inherited_hits) == expected
}

fn test_direct_virtual_lengths_preserve_key_conversion_and_exotic_reads() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	mut script := Script.parse(r'
		function read(base, key) { return base[key]; }
		var visits = 0;
		var sparse = [];
		sparse.length = 4294967295;
		var p = new Proxy([1, 2], {get(target, key) { visits++; return Reflect.get(target, key); }});
		var name = {toString() { visits++; return "length"; }};
		var inherited = Object.create({get length() { visits++; return 42; }});
		read(sparse, "length") === 4294967295 && read("𐐀\uD800", "length") === 3
			&& read(sparse, "lengtx") === undefined && read("abc", Symbol("length")) === undefined
			&& read("abc", name) === 3 && read(p, "length") === 2 && read(inherited, "length") === 42
			&& visits === 3;
	', vm.realm(), 'virtual-length.js', unsafe { nil })!
	assert vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100_000})!.as_bool()
	activity := vm.diagnose_native_code(false)!
	if direct_virtual_length_reads && inline_interpreter_dispatch && use_direct_property_reads()
		&& use_primitive_property_keys() && use_compact_reference_reads() && !convert_constant_keys {
		assert activity.direct_virtual_lengths >= 2
	} else {
		assert activity.direct_virtual_lengths == 0
	}
}

fn test_interpreted_packed_index_reads_keep_property_semantics() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	assert property_native_run(mut vm, '
		function read(array, index) { return array[index] }
		function packedOnly(array, index) { return array[index] }
		var array = [1, undefined, 3];
		var initial = packedOnly(array, 0) === 1 && packedOnly(array, 1) === undefined;
		var negativeZero = read(array, -0) === 1;
		array.length = 1;
		array.length = 3;
		Object.setPrototypeOf(array, {2: 8});
		var inherited = read(array, 2) === 8 && read(array, 1) === undefined;
		array[1] = 4;
		var appended = read(array, 1) === 4;
		Object.defineProperty(array, 1, {get(){return this[0] + 4}});
		var accessed = read(array, 1) === 5;
		array[-1] = 6;
		array[4294967295] = 7;
		var named = read(array, -1) === 6 && read(array, 4294967295) === 7;
		var proxy = new Proxy([1], {get(){return 9}});
		var calls = 0;
		var coerced = read([10], {toString(){calls++;return "0"}}) === 10 && calls === 1;
		var typed = read(new Uint8Array([11]), 0) === 11;
		initial && negativeZero && inherited && appended && accessed && named
			&& read(proxy, 0) === 9 && coerced && typed;
	')!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 0
	eligible := interpreted_packed_index_reads && !keep_dictionary_arrays && use_direct_property_reads()
		&& inline_handlers_by_opcode[int(OpCode.get_property)] == u8(InlineHandler.property_read)
	assert (activity.interpreted_packed_index_hits > 0) == eligible
	tier := vm.native_tier or { panic('Expected native profiling') }
	packed := tier.observed.filter(it.name.str() == 'packedOnly')
	assert packed.len == 1
	assert (packed[0].property_hints.len == 0) == eligible
}

fn test_native_property_library_reopens_with_current_vm_and_no_compiler() {
	cache := os.join_path(os.temp_dir(), 'vox-property-reopen-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	for index in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.use_immutable_compiler_executables(true)!
		vm.profile_native_code()!
		assert property_native_run(mut vm, 'function read(o){return o.x}read({x:42})')!.as_double() == 42
		stats := vm.compile_native_code(cache, if index == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, 1)!
		assert stats.cache_hit == (index == 1)
		vm.diagnose_native_code(true)!
		assert property_native_run(mut vm, 'read({x:"realm-' + index.str() + '"})')!.as_string().str() == 'realm-${index}'
		assert property_native_run(mut vm, 'read({x:7})+read({x:35})')!.as_double() == 42
		activity := vm.diagnose_native_code(false)!
		assert activity.specialized_property_steps > 0
		assert (activity.native_direct_shaped_steps > 0) == (native_direct_property_operands
			&& native_shaped_string_reads && !check_native_property_plans && !checked_interpreter_operands
			&& use_wide_property_hints() && use_direct_property_reads())
		assert vm.interpreter_stack().native_calls[0].property_read_step == unsafe { nil }
		vm.close_native_code()!
	}
}

fn test_native_property_plan_checks_live_storage_and_post_getter_destination() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut executable := &Executable{
		registers_and_locals_count: 8
		instructions: [Instruction{op: .get_property, lhs: Operand.register(4), rhs: Operand.register(5), dst: Operand.register(6)}]
		bytecode_length: 1
	}
	mut object := Object.create(vm.realm(), vm.realm().object_prototype)
	object.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('x'), fn [mut executable] (mut vm VM) !Value {
		executable.instructions[0] = Instruction{...executable.instructions[0], dst: Operand.register(7)}
		return Value.from_i32(42)
	}, unsafe { nil }, attribute_configurable, none)
	mut frame := ExecutionContext.create(8, []Value{}, 0)
	frame.realm = vm.realm()
	frame.executable = executable
	frame.values[4] = Value.from_object(object)
	frame.values[5] = Value.from_string(vm.create_string_from_str('x'))
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	mut invocation := NativeInvocation{vm: vm, executable: executable}
	plan := [u32(0), 4, 5, 6, Operand.register(4).raw, Operand.register(5).raw, Operand.register(6).raw, 8, 0, 0, 0]
	assert native_property_step(voidptr(&invocation), plan.data) == 1
	assert frame.values[7].as_double() == 42
	assert frame.values[6].is_undefined()
	// A changed raw destination must use the generic handler before charging.
	frame.values[7] = Value{}
	assert native_property_step(voidptr(&invocation), plan.data) == 1
	assert frame.values[7].as_double() == 42
	// Layout-valid operands still require actual backing storage checks.
	executable.instructions[0] = Instruction{...executable.instructions[0], dst: Operand.register(6)}
	frame.values = []Value{len: 4, init: Value{}}
	assert native_property_step(voidptr(&invocation), plan.data) == 0xffffffff
	assert invocation.failure?.msg().contains('frame value index')
	invocation.failure = none
	frame.values = []Value{len: 8, init: js_special_empty_value()}
	assert native_property_step(voidptr(&invocation), plan.data) == 0xffffffff
	assert thrown_value(invocation.failure?).as_object().error_message()?.contains('uninitialized operand')

	// The immutable callback checks the live destination after a getter,
	// even when it can reuse the already-validated destination slot.
	object.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('shrink'), fn [mut frame] (mut vm VM) !Value {
		frame.values = []Value{len: 4}
		return Value.from_i32(42)
	}, unsafe { nil }, attribute_configurable, none)
	frame.values = []Value{len: 8}
	frame.values[4] = Value.from_object(object)
	frame.values[5] = Value.from_string(vm.create_string_from_str('shrink'))
	invocation.failure = none
	assert native_owned_property_step(voidptr(&invocation), plan.data) == 0xffffffff
	assert invocation.failure?.msg().contains('frame value index')

	// Even a current shape hint cannot bypass the live destination bound
	// when no getter is involved.
	mut data := Object.create(vm.realm(), vm.realm().object_prototype)
	data.define_direct_property(PropertyName.from_str('x'), Value.from_i32(42), attribute_writable)
	frame.values = []Value{len: 6}
	frame.values[4] = Value.from_object(data)
	frame.values[5] = Value.from_string(vm.create_string_from_str('x'))
	hint := executable.property_hint(0)
	unsafe { *hint = 0 }
	invocation.failure = none
	assert native_owned_property_step(voidptr(&invocation), plan.data) == 0xffffffff
	assert invocation.failure?.msg().contains('frame value index')

	// An empty left operand is diagnosed before an absent right slot.
	frame.values = []Value{len: 5, init: js_special_empty_value()}
	invocation.failure = none
	assert native_owned_property_step(voidptr(&invocation), plan.data) == 0xffffffff
	assert thrown_value(invocation.failure?).as_object().error_message()?.contains('uninitialized operand')
}
