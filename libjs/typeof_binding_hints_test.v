module libjs

import os
import rand

fn test_typeof_binding_hints_follow_live_scopes_and_properties() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	mut script := Script.parse('
		function make(v) { return [() => typeof v, next => { v = next; }]; }
		var a = make(1), b = make(false);
		var observed = [a[0](), b[0]()]; a[1]("str"); observed.push(a[0](), b[0]());
		function beforeInitialization() {
			const read = () => typeof later;
			let previous;
			try { read(); } catch (e) { previous = e.name; }
			let later = 1; return previous + ":" + read();
		}
		observed.push(beforeInitialization());
		globalThis.typeBindingProbe = 1;
		function globalType() { return typeof typeBindingProbe; }
		observed.push(globalType()); delete globalThis.typeBindingProbe; observed.push(globalType());
		var gets = 0;
		Object.defineProperty(globalThis, "typeBindingProbe", { get() { gets++; return 1n; }, configurable: true });
		observed.push(globalType());
		with ({ get typeBindingProbe() { gets++; return "shadow"; } }) { observed.push(typeof typeBindingProbe); }
		observed.push(gets); observed.join(",");', vm.realm(), 'typeof-binding-hints.js', unsafe { nil })!
	assert vm.run(mut script)!.as_string().str() == 'number,boolean,string,boolean,ReferenceError:number,number,undefined,bigint,string,2'
	activity := vm.diagnose_native_code(false)!
	assert (activity.typeof_binding_hint_hits > 0) == use_typeof_binding_hints
	mut shadow := Script.parse('let typeBindingProbe = false; globalType();', vm.realm(), 'typeof-shadow.js', unsafe { nil })!
	assert vm.run(mut shadow)!.as_string().str() == 'boolean'
	vm.close_native_code()!
}

fn test_compiled_typeof_binding_hints_reopen_with_clang_disabled() {
	cache := os.join_path(os.temp_dir(), 'vox-native-typeof-binding-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	for index in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut seed := Script.parse('globalThis.typeBinding = 1; function readType() { return typeof typeBinding; }
			readType(); readType(); readType(); readType();', vm.realm(), 'typeof-binding-native.js', unsafe { nil })!
		assert vm.run(mut seed)!.as_string().str() == 'number'
		stats := vm.compile_native_code(cache, if index == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, 1)!
		assert stats.cache_hit == (index == 1)
		vm.diagnose_native_code(true)!
		mut check := Script.parse('typeBinding = false; var first = readType();
			delete globalThis.typeBinding; first + "," + readType();', vm.realm(), 'typeof-binding-run.js', unsafe { nil })!
		assert vm.run(mut check)!.as_string().str() == 'boolean,undefined'
		activity := vm.diagnose_native_code(false)!
		assert activity.entries >= 2
		assert (activity.typeof_binding_hint_hits > 0) == use_typeof_binding_hints
		vm.close_native_code()!
	}
}
