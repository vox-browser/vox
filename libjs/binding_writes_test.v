// SPDX-License-Identifier: BSD-2-Clause
module libjs

import os
import rand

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

fn test_variable_write_hints_follow_the_live_own_variable_binding() {
	mut vm := VM.create()
	mut frame := create_simple_execution_context(mut vm)
	mut variables := FunctionEnvironment.create(none)
	mut lexicals := DeclarativeEnvironment.create(Environment(variables))
	name := utf16_string('target')
	decoy := utf16_string('decoy')
	variables.create_mutable_binding(mut vm, decoy, false)!
	variables.initialize_binding(mut vm, decoy, Value.from_i32(8), .normal)!
	variables.create_mutable_binding(mut vm, name, true)!
	variables.initialize_binding(mut vm, name, Value.from_i32(1), .normal)!
	lexicals.create_mutable_binding(mut vm, name, false)!
	lexicals.initialize_binding(mut vm, name, Value.from_i32(7), .normal)!
	frame.variable_environment = Environment(variables)
	frame.lexical_environment = Environment(lexicals)
	instruction := Instruction{op: .set_variable, strict: true}
	executable := &Executable{identifier_table: [name], instructions: [instruction], binding_hints: [u32(0)]}
	vm.profile_native_code()!
	vm.diagnose_native_code(true)!
	vm.execute_variable_write(frame, &instruction, executable, Value.from_i32(42), true)!
	vm.execute_variable_write(frame, &instruction, executable, Value.from_i32(43), true)!
	assert executable.binding_hints[0] == 1
	assert variables.get_binding_value(mut vm, name, true)!.as_i32() == 43
	assert variables.get_binding_value(mut vm, decoy, true)!.as_i32() == 8
	assert lexicals.get_binding_value(mut vm, name, true)!.as_i32() == 7
	assert variables.delete_binding(mut vm, name)!
	variables.create_immutable_binding(mut vm, name, true)!
	variables.initialize_binding(mut vm, name, Value.from_i32(9), .normal)!
	if _ := vm.execute_variable_write(frame, &instruction, executable, Value.from_i32(44), true) {
		assert false, 'A stale hint must not bypass assignment to an immutable binding'
	} else {
		assert is_throw_completion(err) && thrown_value(err).as_object().error_kind()? == .type_error
	}
	assert variables.get_binding_value(mut vm, name, true)!.as_i32() == 9
	assert vm.diagnose_native_code(false)!.variable_write_hint_hits == 1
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

fn test_native_binding_writes_preserve_initialization_and_assignment_errors() {
	directory := os.join_path(os.temp_dir(), 'vox-native-binding-writes-${rand.uuid_v4()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('function bindingWrites() {
		let slot = 13;
		const immutable = 17;
		function read() { return slot + immutable; }
		let passed = false;
		try { immutable = 0; } catch (error) { passed = error instanceof TypeError; }
		slot = 25;
		try { later = 1; } catch (error) { passed = passed && error instanceof ReferenceError; }
		try { typeof later; passed = false; } catch (error) { passed = passed && error instanceof ReferenceError; }
		let later = 4;
		let readers = [];
		for (let i = 0; i < 2; ++i) {
			let local = i;
			const copy = local;
			readers[i] = () => local + copy;
			local += 1;
		}
		passed = passed && readers[0]() === 1 && readers[1]() === 3;
		return passed ? read() + later : -1;
	} bindingWrites();', vm.realm(), 'native-binding-writes.js', unsafe { nil })!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_i32() == 46
	interpreted := vm.diagnose_native_code(false)!
	creation_handler := unsafe { InlineHandler(inline_handlers_by_opcode[int(OpCode.create_mutable_binding)]) }
	assert (interpreted.interpreted_binding_creation_steps > 0) == (creation_handler == .binding_creation)
	assert interpreted.native_binding_creation_steps == 0
	mut tier := vm.native_tier or { panic('Missing native tier') }
	selected := tier.observed.filter(it.name.str() == 'bindingWrites')
	assert selected.len == 1
	assert selected[0].instructions.any(it.op == .initialize_binding)
	assert selected[0].instructions.any(it.op == .set_binding)
	assert selected[0].instructions.any(it.op == .create_mutable_binding)
	assert selected[0].instructions.any(it.op == .create_immutable_binding)
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	tier.set_native_entry(selected[0], compiled.entries[0])
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.as_i32() == 46
	activity := vm.diagnose_native_code(false)!
	assert activity.entries == 1
	assert activity.indexed_binding_writes > 0 || !indexed_binding_writes || reference_binding_writes
	direct := direct_binding_write_dispatch && !checked_interpreter_operands
	assert (activity.native_binding_write_steps > 0) == direct
	assert activity.generic_fallbacks.any(it.opcode == 'set_binding') == !direct
	assert activity.generic_fallbacks.any(it.opcode == 'initialize_binding') == !direct
	direct_creation := direct_binding_creation_dispatch && !checked_interpreter_operands
	assert (activity.native_binding_creation_steps > 0) == direct_creation
	assert activity.generic_fallbacks.any(it.opcode == 'create_mutable_binding') == !direct_creation
	assert activity.generic_fallbacks.any(it.opcode == 'create_immutable_binding') == !direct_creation
}
