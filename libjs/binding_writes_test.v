// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn binding_write_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'binding-writes.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 1000000}) or {
		if is_throw_completion(err) {
			return error(thrown_value(err).as_object().error_message() or { thrown_value(err).str() })
		}
		return err
	}
}

fn test_binding_writes_resolve_captured_global_and_object_scopes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert binding_write_eval(mut vm, 'function mk(){var c=0;return function(){c=c+1;return c}}var inc=mk();inc();inc();inc()')!.as_double() == 3
	assert binding_write_eval(mut vm, 'var g=1;let l=2;function w(){g=10;l=20}w();g+l')!.as_double() == 30
	assert binding_write_eval(mut vm, 'var o={x:1};var x=5;with(o){x=2};o.x*10+x')!.as_double() == 25
	assert binding_write_eval(mut vm, 'var p={};var y=5;with(p){y=7};y===7&&!("y" in p)')!.as_bool()
	assert binding_write_eval(mut vm, 'function s(){undeclared_sloppy=4}s();globalThis.undeclared_sloppy')!.as_double() == 4
}

fn test_binding_writes_keep_reference_and_type_errors() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert binding_write_eval(mut vm, 'function s(){"use strict";undeclared_strict=1}try{s();false}catch(e){e instanceof ReferenceError&&!("undeclared_strict" in globalThis)}')!.as_bool()
	assert binding_write_eval(mut vm, 'function t(){q=1;let q}try{t();false}catch(e){e instanceof ReferenceError}')!.as_bool()
	assert binding_write_eval(mut vm, 'const k=1;function c(){k=2}try{c();false}catch(e){e instanceof TypeError&&k===1}')!.as_bool()
	assert binding_write_eval(mut vm, 'function f(){"use strict";const z=1;try{z=2;return false}catch(e){return e instanceof TypeError&&z===1}}f()')!.as_bool()
}

fn test_immediate_binding_writes_reuse_live_indices() {
	mut vm := VM.create()
	mut frame := create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	vm.diagnose_native_code(true)!
	outer := frame.lexical_environment
	for kind in [EnvironmentKind.declarative, .function, .module] {
		mut scope := match kind {
			.declarative { Environment(DeclarativeEnvironment.create(outer)) }
			.function { Environment(FunctionEnvironment.create(outer)) }
			else { Environment(ModuleEnvironment.create(vm.realm())) }
		}
		frame.lexical_environment = scope
		for index in 0 .. binding_lookup_hint_minimum {
			scope.create_mutable_binding(mut vm, utf16_string('other${index}'), false)!
		}
		name := utf16_string('capture')
		scope.create_mutable_binding(mut vm, name, true)!
		diagnose_binding_lookup_for_testing(true)
		vm.put_binding_in_frame(name, Value.from_i32(1), true, true)!
		vm.put_binding_in_frame(name, Value.from_i32(2), true, false)!
		activity := diagnose_binding_lookup_for_testing(false)
		assert activity.hits == (if indexed_binding_writes { u64(1) } else { u64(3) })
		assert activity.misses == 1
		assert scope.get_binding_value(mut vm, name, true)!.as_i32() == 2
		assert scope.delete_binding(mut vm, name)!
		scope.set_permanently_screwed_by_eval()
		scope.create_mutable_binding(mut vm, name, false)!
		vm.put_binding_in_frame(name, Value.from_i32(3), true, true)!
		vm.put_binding_in_frame(name, Value.from_i32(4), true, false)!
		assert scope.get_binding_value(mut vm, name, true)!.as_i32() == 4
	}
	activity := vm.diagnose_native_code(false)!
	assert activity.indexed_binding_writes == (if indexed_binding_writes { u64(6) } else { u64(0) })
}
