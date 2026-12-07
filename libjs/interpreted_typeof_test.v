module libjs

fn test_interpreted_typeof_uses_the_vm_names_for_local_and_global_values() {
	mut previous := unsafe { &PrimitiveString(nil) }
	for _ in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.use_immutable_compiler_executables(true)!
		vm.profile_native_code()!
		vm.diagnose_native_code(true)!
		mut script := Script.parse('function nameOf(x) { return typeof x; }
			var globalName = 2.5;
			[nameOf(undefined), nameOf(null), nameOf(false), nameOf(1), typeof globalName,
			 nameOf("x"), nameOf(Symbol()), nameOf(1n), nameOf({}), nameOf(Math.abs),
			 typeof neverDeclaredInThisScript].join(",");', vm.realm(), 'type-names.js', unsafe { nil })!
		assert vm.run(mut script)!.as_string().str() == 'undefined,object,boolean,number,number,string,symbol,bigint,object,function,undefined'
		activity := vm.diagnose_native_code(false)!
		assert activity.entries == 0
		handler := inline_handlers_by_opcode[int(OpCode.typeof_op)]
		assert (activity.interpreted_typeof_steps > 0) == (handler == u8(InlineHandler.typeof_value))
		mut local := Script.parse('nameOf(0.5)', vm.realm(), 'type-name-root.js', unsafe { nil })!
		result := vm.run(mut local)!.as_string()
		if direct_typeof_dispatch {
			assert voidptr(result) == voidptr(vm.cached_strings.number)
			assert vm.heap_roots().contains(voidptr(result))
		}
		assert voidptr(result) != voidptr(previous)
		previous = result
		vm.close_native_code()!
	}
}

fn test_typeof_retains_binding_errors_and_proxy_callability() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('function nameOf(x) { return typeof x; }
		var callable = Proxy.revocable(() => {}, { get() { throw 1; } });
		var ordinary = Proxy.revocable({}, { get() { throw 2; } });
		callable.revoke(); ordinary.revoke();
		var tdz = false;
		try { typeof later; let later; } catch (e) { tdz = e instanceof ReferenceError; }
		var accessError = false;
		Object.defineProperty(globalThis, "typeGetter", { get() { throw 42; } });
		try { typeof typeGetter; } catch (e) { accessError = e === 42; }
		[nameOf(callable.proxy), nameOf(ordinary.proxy), tdz, accessError].join(":");',
		vm.realm(), 'type-name-errors.js', unsafe { nil })!
	assert vm.run(mut script)!.as_string().str() == 'function:object:true:true'
}
