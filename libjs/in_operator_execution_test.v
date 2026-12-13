module libjs

import os
import rand

fn execute_in_source(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'in.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{ max_instructions: 10000 })
}

fn test_in_operator_sees_own_inherited_symbol_and_numeric_properties() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut prototype := Object.create(vm.realm(), none)
	prototype.create_data_property(mut vm, PropertyName.from_str('inherited'), Value.from_i32(17)) or {
		panic(err)
	}
	mut host := Object.create(vm.realm(), prototype)
	host.create_data_property(mut vm, PropertyName.from_str('answer'), js_undefined()) or {
		panic(err)
	}
	host.create_data_property(mut vm, PropertyName.from_number(3), js_null()) or { panic(err) }
	symbol := Symbol.create(utf16_string('answer'), .unique)
	host.create_data_property(mut vm, PropertyName.from_symbol(symbol), Value.from_bool(false)) or {
		panic(err)
	}
	mut global := vm.get_global_object()
	global.create_data_property(mut vm, PropertyName.from_str('host'), Value.from_object(host)) or {
		panic(err)
	}
	global.create_data_property(mut vm, PropertyName.from_str('key'), Value.from_symbol(symbol)) or {
		panic(err)
	}
	for source, expected in {
		'"answer" in host;':                     true
		'"inherited" in host;':                  true
		'"missing" in host;':                    false
		'key in host;':                          true
		'3 in host;':                            true
		'"3" in host;':                          true
		'3n in host;':                           true
		'"03" in host;':                         false
		'delete host.answer; "answer" in host;': false
		'host.created=1; "created" in host;':    true
	} {
		assert execute_in_source(mut vm, source)!.as_bool() == expected, source
	}
	assert host.get(mut vm, PropertyName.from_str('inherited'))!.as_double() == 17
}

fn test_in_rejects_non_objects_before_key_coercion_and_preserves_throw_cleanup() {
	mut vm := VM.create()
	base := create_simple_execution_context(mut vm)
	mut key := Object.create(vm.realm(), none)
	coerce := NativeFunction.create_raw(mut vm, vm.realm(), none, fn (mut vm VM) !Value {
		assert vm.argument(0).as_string().str() == 'string'
		return throw_completion(Value.from_i32(23))
	}, 1, PropertyName.from_str('coerce'), none)
	key.create_data_property(mut vm, PropertyName.from_symbol(vm.well_known_symbol_to_primitive()),
		Value.from_object(coerce.object)) or { panic(err) }
	mut global := vm.get_global_object()
	global.create_data_property(mut vm, PropertyName.from_str('key'), Value.from_object(key)) or {
		panic(err)
	}
	for source in ['key in null;', 'key in undefined;', 'key in 42;', 'key in "text";',
		'key in true;', 'key in 42n;'] {
		if _ := execute_in_source(mut vm, source) {
			assert false
		} else {
			object := thrown_value(err).as_object()
			assert object.error_kind()? == .type_error
			assert object.error_message()? == "'in' operator must be used on an object"
		}
	}
	if _ := execute_in_source(mut vm, 'key in globalThis;') {
		assert false
	} else {
		assert thrown_value(err).as_i32() == 23
	}
	assert vm.running_execution_context() == base
	assert vm.interpreter_stack().depth() == 0
	assert execute_in_source(mut vm, '"parseInt" in globalThis;')!.as_bool()
}

fn test_property_membership_keeps_live_prototypes_and_virtual_own_keys() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	assert execute_in_source(mut vm, '
		var calls=0, proto=Object.create(null);
		Object.defineProperty(proto,"live",{get(){throw 11},configurable:true});
		var object=Object.create(proto), first="live" in object;
		delete proto.live;
		var removed=!("live" in object), numeric=[,1];
		var proxy=new Proxy({}, {has(target,key){calls++;return key==="hook"}});
		var child=Object.create(proxy), typed=new Uint8Array(1);
		first&&removed&&!("0" in numeric)&&("1" in numeric)&&("length" in numeric)
			&&("hook" in child)&&!("missing" in child)&&calls===2
			&&("0" in typed)&&!("1" in typed)&&("0" in new String("x"))
	')!.as_bool()
	activity := vm.diagnose_native_code(false)!
	assert (activity.direct_property_membership_checks > 0) == direct_property_membership
}

fn test_property_membership_charges_each_ordinary_prototype_lookup() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	key := PropertyName.from_str('inherited')
	mut prototype := Object.create(vm.realm(), none)
	prototype.create_data_property(mut vm, key, js_undefined())!
	object := Object.create(vm.realm(), prototype)
	vm.instruction_budget_active = true
	vm.instruction_budget = 2
	assert object.has_property_checked(mut vm, key)!
	assert vm.instruction_budget == 0
	vm.instruction_budget = 2
	assert !object.has_property_checked(mut vm, PropertyName.from_str('missing'))!
	assert vm.instruction_budget == 0
	vm.instruction_budget = 1
	if _ := object.has_property_checked(mut vm, key) {
		assert false
	} else {
		assert thrown_value(err).as_object().error_message()? == 'LibJS instruction budget exceeded'
	}
}

fn test_compiled_membership_dispatch_preserves_reentry_and_errors() {
	cache := os.join_path(os.temp_dir(), 'vox-native-in-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert execute_in_source(mut vm, '
		function check(key, object) { return key in object; }
		function verify() {
			let coercions=0, traps=0;
			const parent={get present(){throw 91}};
			const child=Object.create(parent);
			const key={ [Symbol.toPrimitive](hint) {
				if (hint!=="string") throw 92;
				coercions++;
				return "present";
			}};
			const proxy=new Proxy(Object.create(null), {has(target,name) {
				traps++;
				if (name==="failure") throw 37;
				return name==="found" && check("present", child);
			}});
			let rejected=false, caught=false;
			try { check(key, null); } catch(e) { rejected=e instanceof TypeError; }
			try { check("failure", proxy); } catch(e) { caught=e===37; }
			return rejected && caught && coercions===0 && check(key, child)
				&& check("found", proxy) && !check("missing", proxy)
				&& traps===3 && coercions===1;
		}
		verify();
	')!.as_bool()
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert execute_in_source(mut vm, 'verify()')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		assert (activity.native_in_steps > 0) ==
			(native && direct_in_dispatch && !checked_interpreter_operands)
		assert activity.generic_fallbacks.any(it.opcode == 'in_op') ==
			(native && (!direct_in_dispatch || checked_interpreter_operands))
		if !native {
			assert (activity.interpreted_in_steps > 0) ==
				(direct_in_dispatch && inline_interpreter_dispatch && os.getenv('VOX_LIBJS_SLOW_CALLING_DISPATCH') == '')
		}
	}
}
