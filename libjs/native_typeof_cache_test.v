module libjs

import os
import rand

fn test_native_typeof_reuses_code_with_current_vm_string_cells_and_no_compiler() {
	set_native_primitive_ops_for_testing(true)
	cache := os.join_path(os.temp_dir(), 'vox-native-typeof-reopen-' + rand.uuid_v4())
	defer { os.rmdir_all(cache) or {} }
	mut previous := unsafe { &PrimitiveString(nil) }
	for index in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		mut script := Script.parse('function kind(x){return typeof x}kind(42)', vm.realm(), 'native-typeof-reopen.js', unsafe { nil })!
		assert vm.run(mut script)!.as_string().str() == 'number'
		stats := vm.compile_native_code(cache, if index == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, 1)!
		assert stats.cache_hit == (index == 1)
		vm.diagnose_native_code(true)!
		result := vm.run(mut script)!.as_string()
		assert voidptr(result) == voidptr(vm.native_type_names[3])
		assert voidptr(result) != voidptr(previous)
		assert vm.heap_roots().contains(voidptr(result))
		assert vm.diagnose_native_code(false)!.fast_steps > 0
		for expression, spelling in {
			'{}': 'object'
			'function () {}': 'function'
			'Math.abs': 'function'
			'Math.abs.bind(null)': 'function'
			'class {}': 'function'
			'new Proxy({}, {get(){throw 42}})': 'object'
			'new Proxy(function () {}, {get(){throw 42}})': 'function'
			'(() => {const p=Proxy.revocable(() => {}, {}); p.revoke(); return p.proxy;})()': 'function'
			'(() => {const p=Proxy.revocable({}, {}); p.revoke(); return p.proxy;})()': 'object'
		} {
			mut check := Script.parse('kind(${expression})', vm.realm(), 'native-object-typeof-check.js', unsafe { nil })!
			vm.diagnose_native_code(true)!
			actual := vm.run(mut check)!.as_string()
			assert actual.str() == spelling
			activity := vm.diagnose_native_code(false)!
			assert activity.entries == 1
			assert activity.generic_fallbacks.any(it.opcode == 'typeof_op') == !native_object_typeof
			if native_object_typeof {
				cell := vm.native_type_names[if spelling == 'object' { 1 } else { 7 }]
				assert voidptr(actual) == voidptr(cell)
				assert vm.heap_roots().contains(voidptr(cell))
			}
		}
		previous = result
		vm.close_native_code()!
	}
}
