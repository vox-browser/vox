module libjs

import os
import rand

fn dynamic_test_cache() string { return os.join_path(os.temp_dir(), 'vox-dynamic-test-' + rand.uuid_v4()) }
fn dynamic_test_script(mut vm VM, source string) !&Script {
	return Script.parse(source, vm.realm(), 'dynamic-dispatch-test.js', unsafe { nil })
}
fn dynamic_test_run(mut vm VM, source string) !Value {
	mut script := dynamic_test_script(mut vm, source)!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100000})
}

fn test_native_fresh_literal_definitions_preserve_holes_and_key_order() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert dynamic_test_run(mut vm, '
		function literalDefinitions(n) {
			let order = "";
			const key = {toString(){order += "k"; return "c"}};
			const o = {a:n, b:n+1, get b(){return 0}, b:n+2, [key]:(order+="v",n+3)};
			const packed = [n,n+1,n+2], sparse = [n,,n+2];
			const d = Object.getOwnPropertyDescriptor(packed,"1");
			return order === "kv" && Object.keys(o).join() === "a,b,c" && o.b === n+2
				&& o.c === n+3 && d.value === n+1 && d.writable && d.enumerable && d.configurable
				&& sparse.length === 3 && !(1 in sparse) && sparse[2] === n+2;
		}
		literalDefinitions(39);
	')!.as_bool()
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert dynamic_test_run(mut vm, 'literalDefinitions(39)')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		assert (activity.reserved_literal_indices > 0) == (fast_literal_data_definitions && !keep_dictionary_arrays)
		specialized := fast_literal_data_definitions && native && !checked_interpreter_operands && !resolve_slow_operands
		assert (activity.native_literal_definition_steps > 0) == specialized
		interpreter_handler := inline_handlers_by_opcode[int(OpCode.define_property)]
		assert (activity.interpreted_literal_definition_steps > 0) == (!native
			&& interpreter_handler == u8(InlineHandler.literal_definition))
		assert activity.generic_fallbacks.any(it.opcode == 'define_property') == (native && !specialized)
		assert (activity.native_literal_allocation_steps > 0) == (native && direct_literal_allocations && !checked_interpreter_operands)
		assert (activity.interpreted_literal_allocation_steps > 0) == (!native && direct_literal_allocations && inline_interpreter_dispatch)
		assert activity.generic_fallbacks.any(it.opcode in ['new_object', 'new_array'])
			== (native && (!direct_literal_allocations || checked_interpreter_operands))
	}
}

fn test_function_literal_dispatch_keeps_closure_identity_and_inferred_field_names() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert dynamic_test_run(mut vm, '
		var keyReads = 0, field = Symbol("field");
		function makeFunction(n) { return function named(x) { return x ? named(x - 1) : n; }; }
		class FunctionHolder { [(++keyReads, field)] = () => this; }
		function checkFunctions() {
			const first = makeFunction(40), second = makeFunction(2);
			const a = new FunctionHolder(), b = new FunctionHolder();
			return first !== second && first.name === "named" && first(2) + second(2) === 42
				&& keyReads === 1 && a[field] !== b[field] && a[field].name === "[field]"
				&& a[field]() === a && b[field]() === b;
		}
		checkFunctions();
	')!.as_bool()
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert dynamic_test_run(mut vm, 'checkFunctions()')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		specialized := native && direct_function_allocations && !checked_interpreter_operands
		assert (activity.native_function_allocation_steps > 0) == specialized
		assert (activity.interpreted_function_allocation_steps > 0)
			== (!native && direct_function_allocations && inline_interpreter_dispatch)
		for opcode in ['new_function', 'new_function_with_name'] {
			assert activity.generic_fallbacks.any(it.opcode == opcode) == (native && !specialized)
		}
		assert vm.interpreter_stack().depth() == 0
	}
}

fn test_retained_binding_reference_keeps_scope_and_missing_name_errors_in_native_code() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert dynamic_test_run(mut vm, '
		var value = 100;
		function verifyReference() {
			var scope = {value: 2}, failed = false;
			with (scope) {
				value += (delete scope.value, 40);
				try { missingReference += 1; } catch (error) { failed = error instanceof ReferenceError; }
				newReference = 7;
			}
			return failed && scope.value === 42 && value === 100 && globalThis.newReference === 7;
		}
		verifyReference();')!.as_bool()
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert dynamic_test_run(mut vm, 'delete globalThis.newReference; verifyReference()')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		specialized := native && direct_binding_reference_dispatch && !checked_interpreter_operands
		assert (activity.native_binding_reference_steps > 0) == specialized
		assert activity.generic_fallbacks.any(it.opcode == 'get_binding_reference') == (native && !specialized)
		assert (activity.interpreted_binding_reference_steps > 0) == (!native
			&& direct_binding_reference_dispatch && inline_interpreter_dispatch && os.getenv('VOX_LIBJS_SLOW_CALLING_DISPATCH') == '')
		if compact_bytecode_binding_references {
			assert activity.compact_binding_references >= 3
		} else {
			assert activity.compact_binding_references == 0
		}
	}
}

fn test_retained_declarative_slots_in_interpreted_and_compiled_assignments() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert dynamic_test_run(mut vm, '
		function verifyCapturedBindings() {
			let captured = 2;
			const fixed = 13;
			const update = () => captured += (captured = 100, 40);
			const assignConst = () => fixed += 1;
			const writeBeforeInit = () => later = 0;
			let readonly = false, tdz = false;
			try { assignConst(); } catch (error) { readonly = error instanceof TypeError; }
			try { writeBeforeInit(); } catch (error) { tdz = error instanceof ReferenceError; }
			let later = 5;
			return update() === 42 && captured === 42 && fixed === 13 && later === 5 && readonly && tdz;
		}
		verifyCapturedBindings();')!.as_bool()
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert dynamic_test_run(mut vm, 'verifyCapturedBindings()')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		specialized := native && direct_binding_reference_dispatch && !checked_interpreter_operands
		assert (activity.native_binding_reference_steps > 0) == specialized
		assert (activity.retained_binding_slot_reads > 0) == (retained_binding_slots && !compact_bytecode_binding_references)
		assert (activity.retained_binding_slot_writes > 0) == (retained_binding_slots && !compact_bytecode_binding_references)
	}
}

fn test_retained_slot_checks_for_a_deleted_and_recreated_binding() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut environment := DeclarativeEnvironment.create(none)
	name := utf16_string('replaced')
	environment.create_mutable_binding(mut vm, name, true)!
	environment.initialize_binding(mut vm, name, Value.from_i32(1), .normal)!
	reference := vm.get_identifier_reference(Environment(environment), name, true, 0)!
	assert reference.retained_declarative_binding() != unsafe { nil }
	assert environment.delete_binding(mut vm, name)!
	environment.create_mutable_binding(mut vm, name, true)!
	environment.initialize_binding(mut vm, name, Value.from_i32(2), .normal)!
	assert reference.retained_declarative_binding() == unsafe { nil }
	assert reference.read_retained_binding(mut vm)!.as_i32() == 2
	reference.write_retained_binding(mut vm, Value.from_i32(42))!
	assert environment.get_binding_value(mut vm, name, true)!.as_i32() == 42
}

fn test_retained_slot_uses_module_storage_for_own_bindings_and_import_hooks_for_aliases() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut target := SourceTextModule.parse('export let live = 7', vm.realm(), 'retained-slots.mjs', unsafe { nil })!
	target.link(mut vm)!
	assert target.evaluate(mut vm)!.promise.state == .fulfilled
	mut scope := ModuleEnvironment.create(vm.realm())
	local := utf16_string('local')
	alias := utf16_string('alias')
	scope.create_mutable_binding(mut vm, local, false)!
	scope.initialize_binding(mut vm, local, Value.from_i32(1), .normal)!
	scope.imports << ModuleImportBinding{name: alias, target: target, target_name: utf16_string('live')}
	local_reference := vm.get_identifier_reference(Environment(scope), local, true, 0)!
	assert local_reference.retained_declarative_binding() != unsafe { nil }
	local_reference.write_retained_binding(mut vm, Value.from_i32(42))!
	assert local_reference.read_retained_binding(mut vm)!.as_i32() == 42
	alias_reference := vm.get_identifier_reference(Environment(scope), alias, true, 0)!
	assert alias_reference.retained_declarative_binding() == unsafe { nil }
	assert alias_reference.read_retained_binding(mut vm)!.as_i32() == 7
	alias_reference.write_retained_binding(mut vm, Value.from_i32(42)) or {
		assert is_throw_completion(err)
		return
	}
	assert false, 'assignment to an import succeeded'
}

fn test_native_this_reads_preserve_receivers_and_uninitialized_derived_this() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	assert dynamic_test_run(mut vm, '
		function ordinary() { return this; }
		function strictThis() { "use strict"; return this; }
		function arrow() { return (() => this)(); }
		function scopedArrow() {
			const outer = this;
			with ({ ignored: true }) { return (() => this)() === outer; }
		}
		class Base {}
		class Child extends Base {
			constructor() {
				let failed = false;
				try { this; } catch (error) { failed = error instanceof ReferenceError; }
				super();
				this.ready = failed && (() => this)() === this;
			}
		}
		function verifyThis() {
			const receiver = {ordinary, strictThis, arrow, scopedArrow};
			return receiver.ordinary() === receiver && receiver.strictThis() === receiver &&
				receiver.arrow() === receiver && receiver.scopedArrow() && ordinary() === globalThis &&
				strictThis() === undefined && strictThis.call(null) === null && new Child().ready;
		}
		verifyThis();')!.as_bool()
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert dynamic_test_run(mut vm, 'verifyThis()')!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		assert activity.generic_fallbacks.any(it.opcode == 'resolve_this_binding') ==
			(native && (!direct_this_dispatch || checked_interpreter_operands))
		assert (activity.native_this_read_steps > 0) ==
			(native && direct_this_dispatch && !checked_interpreter_operands)
		if !native {
			assert (activity.interpreted_this_read_steps > 0) ==
				(direct_this_dispatch && inline_interpreter_dispatch && os.getenv('VOX_LIBJS_SLOW_CALLING_DISPATCH') == '')
		}
		assert (activity.direct_this_binding_reads >= 6) == direct_this_binding
	}
}

fn test_native_dynamic_handlers_share_conversion_throw_call_and_constructor_semantics() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	dynamic_test_run(mut vm, 'function read(o,k){return o[k]} function invoke(o,f,a){return f.call(o,a)} function make(f,a){return new f(a)} function kind(){return typeof neverDeclared} function fail(o,k){try{return read(o,k)}catch(e){return e.message}} function C(a){this.x=a} read({x:1},"x");invoke({},function(a){return a},1);make(C,1);kind();fail({x:1},"x")')!
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for enabled in [false, true] {
		set_native_dynamic_dispatch_for_testing(enabled)
		set_compact_reference_reads_for_testing(enabled)
		vm.diagnose_native_code(true)!
		for source in [
			'read("abc",1)==="b" && read("abc","length")===3',
			'var calls=0;var key={toString(){calls++;return "x"}};read({get x(){calls++;return 42}},key)===42&&calls===2',
			'var calls=0;var key={toString(){calls++;throw 7}};fail(null,key);calls===0',
			'fail({get x(){throw new Error("getter")}},"x")==="getter"',
			'invoke({x:40},function(a){return this.x+a},2)===42',
			'make(C,42).x===42 && kind()==="undefined"',
			'var held;invoke({},function(a){held=arguments;return a},42);held[0]===42',
		] { assert dynamic_test_run(mut vm, source)!.to_boolean(), source }
		snapshot := vm.native_code_activity() or { panic('native diagnostics unavailable') }
		activity := vm.diagnose_native_code(false)!
		assert activity.entries > 0 && activity.slow_steps > 0
		assert activity.generic_fallbacks == snapshot.generic_fallbacks
		assert activity.generic_fallbacks.len > 0
		assert activity.generic_fallbacks.any(it.opcode == 'get_property') == !enabled
		assert vm.native_code_activity() == none
		assert (activity.direct_slow_steps > 0) == enabled
		assert (activity.compact_reference_reads > 0) == enabled
		assert vm.execution_context_stack().len == 1
		assert vm.interpreter_stack().depth() == 0
	}
	assert vm.diagnose_native_code(false)!.generic_fallbacks.len == 0
	set_native_dynamic_dispatch_for_testing(true)
	set_compact_reference_reads_for_testing(true)
}

fn test_native_dynamic_handler_dispatch_keeps_exact_budget_and_unwinding() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := dynamic_test_script(mut vm, 'function write(o){o.x=42;return o.value} function use(f,o){try{return f(o)}finally{}} use(write,{set x(v){this.value=v}})')!
	assert vm.run(mut script)!.as_double() == 42
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	for budget in 1 .. 100 {
		mut results := []string{}
		for enabled in [false, true] {
			set_native_dynamic_dispatch_for_testing(enabled)
			value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(budget)}) or {
				assert is_throw_completion(err)
				assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
				results << thrown_value(err).as_object().error_message() or { '' }
				continue
			}
			results << value.str()
		}
		assert results[0] == results[1], 'budget ${budget}: ${results}'
	}
	set_native_dynamic_dispatch_for_testing(true)
	set_compact_reference_reads_for_testing(true)
}

fn test_addition_dispatch_preserves_coercion_errors_and_live_frame_values() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	name := PropertyName.from_str('replaceValues')
	callback := NativeFunction.create_raw(mut vm, vm.realm(), none, fn (mut vm VM) !Value {
		stack := vm.execution_context_stack()
		mut caller := unsafe { &ExecutionContext(stack[stack.len - 2]) }
		replacement := caller.values.clone()
		assert replacement.data != caller.values.data
		caller.values = replacement
		return Value.from_i32(42)
	}, 0, name, none)
	mut global := vm.get_global_object()
	global.define_direct_property(name, Value.from_object(callback.object), 7)
	dynamic_test_run(mut vm, 'function sum(a,b) {return a+b}
		function caught(a,b) {try{return a+b}catch(err){return err.name||err}}
		sum("x",1);caught("x",Symbol())')!
	setup := '
		var order="";
		var left={valueOf(){order+="l";return "piece"}};
		var right={valueOf(){order+="r";return 7}};'
	for compiled in [false, true] {
		if compiled { vm.compile_native_code(cache, '/usr/bin/clang', 1)! }
		vm.diagnose_native_code(true)!
		dynamic_test_run(mut vm, setup)!
		for source in ['sum(left,right)==="piece7" && order==="lr"',
			'sum(20n,22n)===42n && caught(1n,2)==="TypeError"',
			'caught("x",Symbol())==="TypeError"', 'caught({valueOf(){throw 29}},"x")===29'] {
			assert dynamic_test_run(mut vm, source)!.as_bool(), source
		}
		if !compiled {
			assert dynamic_test_run(mut vm, 'sum("x",{valueOf:replaceValues})==="x42"')!.as_bool()
		}
		activity := vm.diagnose_native_code(false)!
		if compiled {
			assert activity.entries > 0
			assert (activity.native_addition_steps > 0) == (direct_addition_dispatch && !checked_interpreter_operands)
		} else {
			assert activity.entries == 0
			assert (activity.interpreted_addition_steps > 0) == (direct_addition_dispatch && inline_interpreter_dispatch)
		}
		assert vm.execution_context_stack().len == 1 && vm.interpreter_stack().depth() == 0
	}
	// Exercise a host that replaces the current frame during ToPrimitive. The
	// helper must write the result into the live buffer for both operand layouts.
	mut frame := ExecutionContext.create(reserved_register_count + 3, [], 0)
	frame.realm = vm.realm()
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	mut object := Object.create(vm.realm(), none)
	object.define_direct_property(PropertyName.from_str('valueOf'), Value.from_object(callback.object), 7)
	frame.values[reserved_register_count] = Value.from_string(vm.create_string_from_str('x'))
	frame.values[reserved_register_count + 1] = Value.from_object(object)
	instruction := &Instruction{op: .add, lhs: Operand.register(reserved_register_count),
		rhs: Operand.register(reserved_register_count + 1), dst: Operand.register(reserved_register_count + 2)}
	executable := &Executable{}
	slots := &OperandSlots{lhs: u16(reserved_register_count), rhs: u16(reserved_register_count + 1),
		dst: u16(reserved_register_count + 2)}
	for layout in [slots, unsafe { &OperandSlots(nil) }] {
		before := frame.values.data
		assert vm.execute_native_addition(mut frame, instruction, executable, layout, 0)! == 1
		assert frame.values.data != before
		assert frame.values[reserved_register_count + 2].as_string().str() == 'x42'
	}
}

fn test_shaped_property_stores_keep_live_descriptors_and_fallbacks() {
	cache := dynamic_test_cache()
	defer { os.rmdir_all(cache) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	dynamic_test_run(mut vm, 'function store(o, key, value) { "use strict"; o[key] = value; return value; }
		var first = { x: 0, y: 0 }; store(first, "x", 1)')!
	vm.compile_native_code(cache, '/usr/bin/clang', 1)!
	source := '
		first = { x: 0, y: 0 };
		var coercions = 0, setterValue = 0, revised = { y: 2, x: 3 };
		var aliases = { "2": 1, "02": 2 };
		var key = { toString() { ++coercions; return "x"; } };
		var settable = { set x(v) { setterValue = v; } };
		var array = [1, 2, 3];
		store(first, "x", 10); store(first, "x", 11); store(revised, "x", 12);
		store(first, key, 13); store(settable, "x", 14); store(array, "length", 1);
		store(aliases, "2", 20); store(aliases, "2", 21); store(aliases, "02", 22);
		Object.defineProperty(revised, "x", {
			set(value) { setterValue += this.y + value; },
			configurable: true
		});
		store(revised, "x", 15);
		Object.defineProperty(revised, "x", { value: 0, writable: true });
		store(revised, "x", 12);
		var threw = false;
		Object.defineProperty(first, "x", { writable: false });
		try { store(first, "x", 99); } catch (error) { threw = error instanceof TypeError; }
		var effects = "", child = Object.create({ set x(v) { effects += this.label + v; } });
		child.label = "s";
		store(child, "x", 5);
		var proxy = new Proxy({}, { set(target, name, value, receiver) {
			if (receiver !== proxy || name !== "x") throw "receiver";
			effects += "p" + value;
			return true;
		} });
		store(proxy, "x", 6);
		var nullBase = false, setterThrew = false;
		try { store(null, key, 7); } catch (error) { nullBase = error instanceof TypeError; }
		try { store({ set x(v) { throw v; } }, "x", 8); } catch (error) { setterThrew = error === 8; }
		threw && first.x === 13 && first.y === 0 && revised.x === 12 && revised.y === 2 &&
			coercions === 1 && setterValue === 31 && array.length === 1 &&
			aliases[2] === 21 && aliases["02"] === 22 && effects === "s5p6" && nullBase && setterThrew;
	'
	for native in [false, true] {
		vm.use_native_code(native)!
		vm.diagnose_native_code(true)!
		assert dynamic_test_run(mut vm, source)!.to_boolean()
		activity := vm.diagnose_native_code(false)!
		assert (activity.entries > 0) == native
		direct := native && direct_native_property_write_dispatch
		assert (activity.native_property_write_fallback_steps > 0) == direct
		assert activity.generic_fallbacks.any(it.opcode == 'put_property') == (native && !direct)
		revised := vm.realm().global_object_record().get(mut vm, PropertyName.from_str('revised'))!.as_object()
		shaped := revised.property_shape != unsafe { nil } && use_direct_accessor_dispatch()
		if native && shaped && native_shaped_property_writes && !resolve_slow_operands && !checked_interpreter_operands {
			assert activity.native_shaped_property_stores >= 3
		} else {
			assert activity.native_shaped_property_stores == 0
		}
		if !native && shaped && inline_interpreter_dispatch && interpreted_shaped_property_writes && !convert_constant_keys {
			assert activity.interpreted_shaped_property_stores >= 3
		} else if !native || !interpreted_shaped_property_writes {
			assert activity.interpreted_shaped_property_stores == 0
		}
	}
}

fn test_dynamic_dispatch_checks_actual_frame_storage_after_operand_layout_validation() {
	mut frame := ExecutionContext{values: [Value.from_i32(1)]}
	assert frame.checked_dispatch_value(0)!.as_double() == 1
	frame.store_dispatch_value(0, Value.from_i32(42))!
	assert frame.values[0].as_double() == 42
	for index in [u32(1), 0xffffffff] {
		if _ := frame.checked_dispatch_value(index) { assert false }
		if _ := frame.store_dispatch_value(index, js_undefined()) { assert false }
	}
	frame.values = []Value{}
	if _ := frame.checked_dispatch_value(0) { assert false }
	if _ := frame.store_dispatch_value(0, js_undefined()) { assert false }
}

fn test_compact_binding_reads_preserve_with_proxy_receiver_and_tdz() {
	mut vm := VM.create()
	mut frame := create_simple_execution_context(mut vm)
	outer := frame.lexical_environment
	global := vm.realm().global_object_record()
	proxy := dynamic_test_run(mut vm, 'var readLog="";var readTarget={x:42,f:function(){return this.x}};new Proxy(readTarget,{has(t,k){readLog+="h:"+(typeof k==="symbol"?"symbol":k)+";";return Reflect.has(t,k)},get(t,k,r){readLog+="g:"+(typeof k==="symbol"?"symbol":k)+";";return Reflect.get(t,k,r)}})')!.as_object()
	for with_environment in [false, true] {
		frame.lexical_environment = Environment(ObjectEnvironment.create(proxy, with_environment, outer))
		global.set(mut vm, PropertyName.from_str('readLog'), Value.from_string(vm.empty_string()), .yes)!
		reference := vm.resolve_binding(utf16_string('f'), false, none)!
		baseline := reference.get_value(mut vm)!
		baseline_log := global.get(mut vm, PropertyName.from_str('readLog'))!.as_string().str()
		global.set(mut vm, PropertyName.from_str('readLog'), Value.from_string(vm.empty_string()), .yes)!
		value, receiver := vm.resolve_compact_read(utf16_string('f'), false, true, false)!
		assert value.cell() == baseline.cell()
		assert global.get(mut vm, PropertyName.from_str('readLog'))!.as_string().str() == baseline_log
		assert receiver.is_object() == with_environment
		if with_environment { assert voidptr(receiver.as_object()) == voidptr(proxy) }
	}
	mut lexical := DeclarativeEnvironment.create(outer)
	lexical.create_mutable_binding(mut vm, utf16_string('late'), false)!
	frame.lexical_environment = Environment(lexical)
	if _, _ := vm.resolve_compact_read(utf16_string('late'), false, false, true) { assert false }
	else { assert thrown_value(err).as_object().error_kind()? == .reference_error }
	missing, receiver := vm.resolve_compact_read(utf16_string('missing'), false, false, true)!
	assert missing.is_undefined() && receiver.is_undefined()
	if _, _ := vm.resolve_compact_read(utf16_string('missing'), false, true, false) { assert false }
	else { assert thrown_value(err).as_object().error_kind()? == .reference_error }
	frame.lexical_environment = outer
}

fn test_interpreted_binding_hints_keep_live_tdz_and_callee_receivers() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	result := dynamic_test_run(mut vm, '
		function scope(early) {
			function read() { return value }
			function target() { "use strict"; return this === undefined }
			function callTarget() { return target() }
			if (early) {
				try { return read() } catch (e) { return e.name }
			}
			let value = 42;
			return read() === 42 && callTarget();
		}
		function scopedCall(object) { with (object) return method() }
		var receiver = {method: function () { return this === receiver }};
		scope(false) && scope(false) && scope(true) === "ReferenceError" && scopedCall(receiver)
	')!
	assert result.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.interpreted_binding_hint_hits > 0
	if inline_interpreted_binding_hints
		&& inline_handlers_by_opcode[int(OpCode.get_binding)] == u8(InlineHandler.binding_read) {
		assert activity.inline_interpreted_binding_hint_hits == activity.interpreted_binding_hint_hits
	} else {
		assert activity.inline_interpreted_binding_hint_hits == 0
	}
	assert activity.entries == 0 && activity.native_direct_binding_hops == 0
}

fn test_inline_binding_activity_tracks_diagnostics_across_frames() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	dynamic_test_run(mut vm, '
		function outer(n) {
			function read() { return n }
			function call() { return read() }
			return call() + call()
		}
		outer(1)
	')!
	for enabled in [true, false, true] {
		vm.diagnose_native_code(enabled)!
		assert dynamic_test_run(mut vm, 'outer(21) === 42')!.as_bool()
		stats := vm.diagnose_native_code(false)!
		assert stats.compact_reference_reads >= stats.interpreted_binding_hint_hits
		assert stats.interpreted_binding_hint_hits >= stats.inline_interpreted_binding_hint_hits
		if !enabled {
			assert stats.compact_reference_reads == 0
		} else if inline_interpreted_binding_hints && inline_interpreter_dispatch
			&& inline_handlers_by_opcode[int(OpCode.get_binding)] == u8(InlineHandler.binding_read) {
			assert stats.inline_interpreted_binding_hint_hits > 0
		}
	}
}
