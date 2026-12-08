module libjs

import dl
import os
import rand

fn test_bulk_function_plan_preserves_values_guards_budget_and_suspension() {
	if !native_bulk_functions_enabled || !use_native_word_literals() { return }
	native_bulk_functions_for_test = true
	defer { native_bulk_functions_for_test = false }
	tmp := os.getenv('TMPDIR')
	directory := os.join_path(if tmp == '' { os.temp_dir() } else { tmp }, 'vox-native-function-plan-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('function read(o, value, factor, flag) {
		try {
			if (value == null || null != o && o[0] == null) return "missing";
			var numeric = +value, n = (numeric * factor + 5) | 0;
			if (flag) n = (n >> 1) ^ 3;
			else n = n % 5;
			return [n, typeof value, "a" < "b", numeric == "4", o.length, o[0], o.x, o.y ?? "fallback"].join(":");
		} catch (error) { return error; }
	}
	function* take(o) { var n = (o.x + 1) * 2 - 26; if (n > 0) yield n; return o[0] * 3 - 6; }
	var boundData = {x: 5, y: 12, z: 25};
	function readBound() {
		try { return boundData.x + boundData.y + boundData.z; }
		catch (error) { return error; }
	}
	var target = function() { "use strict"; return this === undefined ? 17 : 99; };
	function callBound() {
		try { return target() + target(); }
		catch (error) { return error; }
	}
	var array = [6]; array.x = 25;
	var iterator = take(array);
	var firstBound = readBound();
	var firstCall = callBound();
	boundData = {get x(){throw 15}};
	target = function() { throw 73; };
	[read(array,4,2,true), read(array,{valueOf(){return 4}},2,false),
	 read({0:6,get length(){throw 77}},4,2,false), iterator.next().value, iterator.next().value,
	 read(array,undefined,2,false), read({},4,2,false), firstBound, readBound(), firstCall, callBound()].join("|");',
		vm.realm(), 'bulk-function-plan.js', unsafe { nil })!
	mut tier := vm.native_tier or { panic('Missing native tier') }
	expected := vm.run(mut script)!.as_string().utf16_string().str()
	assert expected == '5:number:true:true:1:6:25:fallback|3:object:true:true:1:6:25:fallback|77|26|12|missing|missing|42|15|34|73'
	selected := tier.observed
	assert selected.any(it.instructions.len >= native_bulk_function_minimum
		&& it.instructions.any(it.op == .generator_start))
	read := selected.filter(it.name.str() == 'read')[0]
	read_plan := native_bulk_function(read, native_bulk_function_minimum)!
	assert read_plan.steps.filter(it[0] == native_plan_nullish_equality).len == if native_nullish_literal_equality { 3 } else { 0 }
	bound := selected.filter(it.name.str() == 'readBound')[0]
	bound_plan := native_bulk_function(bound, native_bulk_function_minimum)!
	assert bound_plan.steps.any(it[0] == native_plan_binding_property) == native_binding_property_pairs_enabled
	for index, row in bound_plan.steps {
		if row[0] == native_plan_binding_property { assert bound_plan.steps[index + 1][0] == native_plan_property }
	}
	call_bound := selected.filter(it.name.str() == 'callBound')[0]
	call_plan := native_bulk_function(call_bound, native_bulk_function_minimum)!
	assert call_plan.steps.filter(it[0] == native_plan_binding_call).len == if native_binding_call_pairs_enabled { 2 } else { 0 }
	for index, row in call_plan.steps {
		if row[0] == native_plan_binding_call {
			assert call_plan.steps[index + 1][0] == native_plan_call
			assert row[3] == call_plan.steps[index + 1][1]
		}
	}
	source, fast_count := native_source(selected, true)!
	assert source.contains('return run_bulk_function(state,v,budget,limited,pc,slow,fast_steps,argc,')
	assert fast_count > 20
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	for index, executable in selected { tier.set_native_entry(executable, compiled.entries[index]) }
	mut modes := [][]string{}
	for enabled in [false, true] {
		vm.use_native_code(enabled)!
		vm.diagnose_native_code(true)!
		assert vm.run(mut script)!.as_string().utf16_string().str() == expected
		mut observed := []string{}
		for budget in 1 .. 300 {
			if value := vm.run_with_limits(mut script, ExecutionLimits{max_instructions: u64(budget)}) {
				observed << value.str()
			} else {
				assert is_throw_completion(err)
				observed << (thrown_value(err).as_object().error_message() or { '' })
			}
			assert vm.interpreter_stack().native_depth == 0 && !vm.instruction_budget_active
		}
		activity := vm.diagnose_native_code(false)!
		assert (activity.fast_steps > 20 && activity.specialized_property_steps > 0) == enabled
		assert (activity.native_length_steps > 0 && activity.native_index_steps > 0) == enabled
		assert (activity.planned_call_steps > 0) == (enabled && use_native_call_plans())
		assert (activity.native_binding_call_pairs > 0) == (enabled && native_binding_call_pairs_enabled && use_native_binding_reads())
		assert (activity.native_packed_named_hits > 0) == (enabled && native_packed_named_reads
			&& native_shaped_string_reads && native_direct_property_operands && !check_native_property_plans
			&& !checked_interpreter_operands && use_native_dynamic_dispatch() && use_wide_property_hints()
			&& use_direct_property_reads() && use_compact_reference_reads() && use_primitive_property_keys())
		modes << observed
	}
	assert modes[0] == modes[1]
}

fn test_bulk_computed_reads_check_the_live_key_and_preserve_property_semantics() {
	if !native_bulk_functions_enabled || !use_native_word_literals() || !use_native_primitive_ops() { return }
	native_bulk_functions_for_test = true
	defer { native_bulk_functions_for_test = false }
	directory := os.join_path(os.temp_dir(), 'vox-bulk-named-${rand.uuid_v4()}')
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('function read(o,k) {
		var first=o[k], second=o[k], third=o[k];
		return [first, second, third];
	}
	var item={"résumé":40,"résumè":50, "":undefined};
	var initial=read(item,"résumé").join(":")==="40:40:40";
	item["résumé"]=41;
	var changed=read(item,"résumé").join(":")==="41:41:41";
	var other=read(item,"résumè").join(":")==="50:50:50";
	var empty=read(item,"").every(v=>v===undefined);
	var reordered=read({"résumè":42,"résumé":43},"résumè").join(":")==="42:42:42";
	var calls=0;
	Object.defineProperty(item,"résumè",{get(){return ++calls},configurable:true});
	var getter=read(item,"résumè").join(":")==="1:2:3" && calls===3;
	delete item["résumè"];
	Object.setPrototypeOf(item,{"résumè":55});
	var inherited=read(item,"résumè").join(":")==="55:55:55";
	var length=read([1,2,3],"length").join(":")==="3:3:3";
	var index=read([1,2,3],"0").join(":")==="1:1:1";
	var numeric=read([1,2,3],1).join(":")==="2:2:2";
	var conversions=0;
	var coerced=read({x:57},{toString(){conversions++;return "x"}}).join(":")==="57:57:57" && conversions===3;
	var proxy=new Proxy({x:60},{get(o,k){return o[k]+1}});
	var trapped=read(proxy,"x").join(":")==="61:61:61";
	var f=function(){};
	var prototypes=read(f,"prototype").every(v=>v.constructor===f);
	initial && changed && other && empty && reordered && getter && inherited && length && index && numeric && coerced && trapped && prototypes;',
		vm.realm(), 'bulk-named-property.js', unsafe { nil })!
	assert vm.run(mut script)!.to_boolean()
	mut tier := vm.native_tier or { panic('Missing native tier') }
	selected := tier.observed.filter(it.name.str() == 'read')
	assert selected.len == 1 && selected[0].instructions.len >= native_bulk_function_minimum
	plan := native_bulk_function(selected[0], native_bulk_function_minimum)!
	assert plan.steps.filter(it[0] == native_plan_index).len == 3
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	tier.set_native_entry(selected[0], compiled.entries[0])
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	assert activity.entries >= 13 && activity.specialized_property_steps > 0
	assert activity.native_index_steps > 0
	assert activity.native_packed_named_hits == activity.native_packed_computed_name_hits
	assert (activity.native_packed_computed_name_hits > 0) == (native_packed_computed_names
		&& native_packed_named_reads && native_shaped_string_reads
		&& native_direct_property_operands && !check_native_property_plans && !checked_interpreter_operands
		&& use_native_dynamic_dispatch() && use_wide_property_hints() && use_direct_property_reads()
		&& use_compact_reference_reads() && use_primitive_property_keys())
}

fn test_bulk_call_operands_preserve_receivers_and_exception_targets() {
	if !native_bulk_functions_enabled || !use_native_word_literals() { return }
	native_bulk_functions_for_test = true
	defer { native_bulk_functions_for_test = false }
	directory := os.join_path(os.temp_dir(), 'vox-bulk-call-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	vm.use_immutable_compiler_executables(true)!
	vm.profile_native_code()!
	defer { vm.close_native_code() or {} }
	mut script := Script.parse('
		function method(a,b) { if (a < 0) throw this.reason; return this.base + a + (b === undefined ? 2 : b); }
		function empty() { if (this.fail) throw this.reason; return this.base; }
		function invoke(o,a) {
			try {
				var firstWithoutArguments = o.empty();
				var first = o.method(a);
				var second = o.method(a,3);
				return (first + second + firstWithoutArguments) * 2 - 53;
			}
			catch (e) { return e; }
		}
		var o = {base:10, reason:{}, method:method, empty:empty};
		function collect(a,b) { return arguments }
		function pass(a,b) {
			var before = collect(a,b);
			var reversed = collect(b,a);
			if (before.length === 2 && reversed[0] === b && reversed[1] === a) return before;
			throw 0;
		}
		var saved = pass(17,25);
		invoke(o,4) === 33 && invoke(o,-1) === o.reason &&
			invoke({empty:empty, method:0},4) instanceof TypeError &&
			invoke({empty:empty, method:method, reason:o.reason, fail:true},4) === o.reason &&
			saved[0] === 17 && saved[1] === 25;
	', vm.realm(), 'planned-native-call.js', unsafe { nil })!
	assert vm.run(mut script)!.to_boolean()
	mut tier := vm.native_tier or { panic('Missing native tier') }
	selected := tier.observed
	assert selected.any(it.name.str() == 'invoke' && it.instructions.len >= native_bulk_function_minimum
		&& it.instructions.filter(it.op == .call).len == 3)
	invoke := selected.filter(it.name.str() == 'invoke')[0]
	rows := native_bulk_function(invoke, native_bulk_function_minimum)!.steps
	assert rows.any(it[0] == native_plan_call && it[4] != 0)
	assert rows.any(it[0] == native_plan_call && it[4] == 0)
	build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
	compiled := build.load(build.compile()!)!
	tier.handle = compiled.handle
	tier.profiling = false
	for index, executable in selected { tier.set_native_entry(executable, compiled.entries[index]) }
	vm.use_native_code(true)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.to_boolean()
	activity := vm.diagnose_native_code(false)!
	calls := activity.planned_call_steps
	assert if use_native_call_plans() { calls >= 4 } else { calls == 0 }, 'planned calls: ${calls}'
	assert (activity.single_call_arguments_borrowed > 0) == (single_call_argument_slot_enabled && !checked_interpreter_operands)
	assert (activity.native_call_argument_spans > 0) == (use_native_call_plans() && native_call_argument_spans)
	assert (activity.native_call_argument_pairs > 0) == (use_native_call_plans()
		&& native_call_argument_pairs && stack_argument_snapshots_enabled)
	// Existing entries remain callable after compiler ownership is revoked.
	// They must take the checked dispatcher because operands may be edited.
	vm.use_immutable_compiler_executables(false)!
	vm.diagnose_native_code(true)!
	assert vm.run(mut script)!.to_boolean()
	assert vm.diagnose_native_code(false)!.planned_call_steps == 0
	assert vm.interpreter_stack().native_depth == 0
}

fn test_planned_call_preserves_operand_errors_and_uses_live_destination() {
	mut vm := VM.create()
	mut frame := create_simple_execution_context(mut vm)
	callback := NativeFunction.create(mut vm, vm.realm(), none, fn (mut vm VM) !Value {
		stack := vm.execution_context_stack()
		mut caller := unsafe { &ExecutionContext(stack[stack.len - 2]) }
		caller.values = caller.values.clone()
		return Value.from_i32(42)
	}, 0, PropertyName.from_str('replaceRegisters'), none)
	frame.values = [js_special_empty_value(), js_undefined(), js_special_empty_value()]
	instruction := &Instruction{op: .call}
	executable := &Executable{}
	invalid_receiver := [u32(0), 3, 2, 0, 0]!
	if _ := vm.execute_planned_call(mut frame, instruction, executable, &invalid_receiver[0]) {
		assert false, 'an uninitialized callee must fail before looking up the receiver'
	} else {
		assert is_throw_completion(err)
		assert (thrown_value(err).as_object().error_message() or { '' }) == 'Bytecode read an uninitialized operand'
	}
	frame.values[0] = Value.from_object(callback.object)
	if _ := vm.execute_planned_call(mut frame, instruction, executable, &invalid_receiver[0]) {
		assert false, 'a receiver outside the current frame must fail'
	} else {
		assert err.msg() == 'Bytecode frame value index out of range'
	}
	operands := [u32(0), 1, 2, 0, 0]!
	previous := frame.values.data
	vm.execute_planned_call(mut frame, instruction, executable, &operands[0])!
	assert frame.values.data != previous
	assert frame.values[2].as_i32() == 42
}

fn test_compiled_call_span_requires_adjacent_valid_frame_slots() {
	executable := &Executable{
		registers_and_locals_count: 10
		local_index_base:          8
		local_variable_names:      [utf16_string('a'), utf16_string('b')]
		constants:                 [js_undefined(), js_null()]
		argument_operands:         [
			Operand.register(6), Operand.register(7), Operand.local(0), Operand.local(1),
			Operand.constant(0), Operand.constant(1), Operand.argument(0),
		]
	}
	assert native_call_argument_span(InstructionArguments{ offset: 0, len: 6 }, executable) == 7
	assert native_call_argument_span(InstructionArguments{ offset: 2, len: 2 }, executable) == 9
	assert native_call_argument_span(InstructionArguments{ offset: 4, len: 2 }, executable) == 11
	assert native_call_argument_span(InstructionArguments{ offset: 6, len: 1 }, executable) == 0
	assert native_call_argument_span(InstructionArguments{ offset: 7, len: 1 }, executable) == 0
	assert native_call_argument_span(InstructionArguments{ offset: 0, len: 0 }, executable) == 0
	scattered := &Executable{...executable, argument_operands: [Operand.register(7), Operand.register(6)]}
	assert native_call_argument_span(InstructionArguments{ offset: 0, len: 2 }, scattered) == 0
}

fn test_compiled_call_pair_keeps_slot_order_and_falls_back_for_wide_slots() {
	executable := &Executable{
		registers_and_locals_count: 65537
		argument_operands:         [
			Operand.register(42), Operand.register(8), Operand.register(65535), Operand.register(6),
		]
	}
	assert native_call_argument_pair(InstructionArguments{ offset: 0, len: 2 }, executable) == 0x9002b
	assert native_call_argument_pair(InstructionArguments{ offset: 1, len: 2 }, executable) == 0
	assert native_call_argument_pair(InstructionArguments{ offset: 3, len: 2 }, executable) == 0
}

fn test_direct_call_argument_plan_matches_checked_span_and_pair() {
	executable := &Executable{
		registers_and_locals_count: 65538
		local_index_base: 65536
		local_variable_names: [utf16_string('a'), utf16_string('b')]
		constants: [js_null(), js_undefined()]
		argument_operands: [
			Operand.register(4), Operand.register(8), Operand.register(9), Operand.register(9),
			Operand.register(65534), Operand.register(65535), Operand.local(0), Operand.local(1),
			Operand.constant(0), Operand.constant(1), Operand.argument(0), Operand{},
			Operand.local(2), Operand.constant(2), Operand.register(65538),
		]
	}
	// Cover reversed and repeated slots, transitions between operand kinds,
	// wide consecutive slots, malformed operands and truncated ranges.
	for offset in 0 .. executable.argument_operands.len + 1 {
		for count in 0 .. call_argument_workspace_capacity + 2 {
			arguments := InstructionArguments{offset: u32(offset), len: u32(count)}
			span, pair := native_call_argument_plan(arguments, executable, false)
			direct_span, direct_pair := native_call_argument_plan(arguments, executable, true)
			assert span == direct_span && pair == direct_pair
		}
	}
	span, pair := native_call_argument_plan(InstructionArguments{offset: 0xffffffff, len: 2},
		executable, true)
	assert span == 0 && pair == 0
}

fn unexpected_packaged_runner_step(_ voidptr, pc u32) u32 {
	panic('Unexpected VM fallback at ${pc}')
}

struct NativeMovePairFallback {
mut:
	position u32 = 0xffffffff
}

fn record_native_move_pair_fallback(opaque voidptr, pc u32) u32 {
	mut fallback := unsafe { &NativeMovePairFallback(opaque) }
	fallback.position = pc
	return 0xffffffff
}

fn test_bulk_move_pairs_preserve_taken_branches_resume_and_budget() {
	if !native_bulk_functions_enabled || !use_native_word_literals() || !use_native_primitive_ops() { return }
	native_bulk_functions_for_test = true
	defer { native_bulk_functions_for_test = false }
	directory := os.join_path(os.temp_dir(), 'vox-native-move-pairs-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	source_slot := Operand.register(5)
	result_slot := Operand.register(6)
	instructions := [
		Instruction{op: .mov, lhs: Operand.constant(0), dst: source_slot},
		Instruction{op: .mov, lhs: source_slot, dst: result_slot},
		Instruction{op: .mov, lhs: Operand.constant(1), dst: source_slot},
		Instruction{op: .jump_if_false, lhs: source_slot, target: 6},
		Instruction{op: .mov, lhs: Operand.constant(2), dst: result_slot},
		Instruction{op: .jump, target: 6},
		Instruction{op: .nop}, Instruction{op: .nop}, Instruction{op: .nop},
		Instruction{op: .nop}, Instruction{op: .nop},
		Instruction{op: .end, lhs: result_slot},
	]
	executable := &Executable{
		registers_and_locals_count: 7
		constants:                   [Value.from_bool(true), Value.from_bool(false), Value.from_i32(12)]
		instructions:                instructions
		bytecode_length:             u32(instructions.len)
	}
	rows := native_bulk_function(executable, native_bulk_function_minimum)!.steps
	mut reference_rows := [][6]u32{len: instructions.len}
	reference := lower_native_bulk_function(executable, mut reference_rows, false)!
	assert rows == reference.steps
	assert rows[0][0] == if native_move_pairs_enabled { native_plan_move_pair } else { native_plan_move }
	assert rows[1][0] == native_plan_move
	assert rows[2][0] == if native_move_pairs_enabled { native_plan_move_branch } else { native_plan_move }
	assert rows[3][0] == native_bulk_jump_false_step
	build := prepare_native_library([executable], directory, '/usr/bin/clang', true)!
	defer { build.discard() }
	compiled := build.load(build.compile()!)!
	defer { dl.close(compiled.handle) }
	entry := compiled.entries[0]
	for start in [u32(0), 1, 3] {
		mut frame := ExecutionContext.create(7, executable.constants, 0)
		frame.values[5] = Value.from_bool(start == 3)
		mut budget := u64(32)
		mut steps := u64(0)
		mut pc := start
		assert entry(unsafe { nil }, frame.values.data, &budget, 1, &pc,
			unexpected_packaged_runner_step, &steps, 0) == 0xffffffff
		assert pc == 0xfffffffe && budget + steps == 32
		value := frame.values[register_return_value]
		match start {
			0 { assert value.is_boolean() && value.as_bool() && steps == 10 }
			1 { assert value.is_boolean() && !value.as_bool() && steps == 9 }
			else { assert value.as_i32() == 12 && steps == 9 }
		}
	}
	for start in [u32(0), 2] {
		for available in [u64(0), 1] {
			mut frame := ExecutionContext.create(7, executable.constants, 0)
			mut fallback := NativeMovePairFallback{}
			mut pc := start
			mut budget := available
			mut steps := u64(0)
			assert entry(&fallback, frame.values.data, &budget, 1, &pc,
				record_native_move_pair_fallback, &steps, 0) == 0xffffffff
			assert fallback.position == start + u32(available)
			assert budget == 0 && steps == available
			if available == 1 { assert frame.values[5].as_bool() == (start == 0) }
		}
	}
}

fn test_native_move_pairs_require_the_branch_to_read_the_written_slot() {
	written := Operand.register(5)
	other := Operand.register(6)
	instructions := [
		Instruction{op: .mov, lhs: other, dst: written},
		Instruction{op: .jump_if_true, lhs: other, target: 5},
		Instruction{op: .mov, lhs: other, dst: written},
		Instruction{op: .jump_if_true, lhs: written, target: 5},
		Instruction{op: .mov, lhs: written, dst: other},
		Instruction{op: .nop},
	]
	executable := &Executable{
		registers_and_locals_count: 7
		instructions: instructions
		bytecode_length: u32(instructions.len)
	}
	mut direct_rows := [][6]u32{len: instructions.len}
	mut reference_rows := [][6]u32{len: instructions.len}
	direct := lower_native_bulk_function(executable, mut direct_rows, true)!
	reference := lower_native_bulk_function(executable, mut reference_rows, false)!
	assert direct.steps == reference.steps && direct.fast_count == reference.fast_count
	assert direct.steps[0][0] == native_plan_move
	assert direct.steps[1][0] == native_bulk_jump_true_step
	assert direct.steps[2][0] == if native_move_pairs_enabled { native_plan_move_branch } else { native_plan_move }
	assert direct.steps[3][0] == native_bulk_jump_true_step
	assert direct.steps[4][0] == native_plan_move
}

fn test_packaged_bulk_runner_links_and_invalid_object_uses_full_source() {
	$if macos && arm64 {
		if !native_compiler_preamble_enabled || !native_bulk_functions_enabled || !use_native_word_literals() { return }
		native_bulk_functions_for_test = true
		defer { native_bulk_functions_for_test = false }
		tmp := os.getenv_opt('TMPDIR') or { os.temp_dir() }
		directory := os.join_path(tmp, 'vox-packaged-runner-' + rand.uuid_v4())
		os.mkdir(directory)!
		defer { os.rmdir_all(directory) or {} }
		runner_source := os.join_path(directory, 'runner.c')
		runner_name := write_native_bulk_runner_source(runner_source)!
		runner := os.join_path(directory, runner_name)
		run_native_compiler(['/usr/bin/clang', '-O2', '-std=c11', '-fno-strict-aliasing', '-c',
			runner_source, '-o', runner])!
		mut instructions := [Instruction{op: .mov, lhs: Operand.constant(0), dst: Operand.register(5)}]
		for _ in 1 .. native_bulk_function_minimum - 1 { instructions << Instruction{op: .nop} }
		instructions << Instruction{op: .end, lhs: Operand.register(5)}
		mut executable := &Executable{
			registers_and_locals_count: 6
			constants: [Value.from_i32(17), Value.from_i32(29)]
			instructions: instructions
			bytecode_length: u32(instructions.len)
		}
		selected := []&Executable{len: native_startup_batch_functions + 1, init: executable}
		for index, expected in executable.constants {
			executable.instructions[0].lhs = Operand.constant(u32(index))
			build := prepare_native_library(selected, directory, '/usr/bin/clang', true)!
			source := os.read_file(os.join_path(build.job, 'code.c'))!
			preamble := source[..build.preamble_length]
			assert native_bulk_runner_filename(preamble) == runner_name
			definition := preamble.index(native_bulk_runner_definition) or { panic('Missing bulk runner definition') }
			declarations := preamble[..definition] + native_bulk_runner_external + ';\n'
			pch := os.join_path(directory, 'preamble-${native_cache_digest_string(declarations)}.pch')
			if index == 1 { os.write_file(runner, 'not a valid object')! }
			linked := NativeLibraryBuild{...build, runner_object: runner}
			compiled := linked.load(linked.compile()!)!
			defer { dl.close(compiled.handle) }
			entry := compiled.entries.last()
			for mode in [u8(0), 1, native_limited_without_counters] {
				frame := ExecutionContext.create(6, executable.constants, 0)
				mut budget := u64(instructions.len)
				mut pc := u32(0)
				mut steps := u64(0)
				counter := if mode == 1 { &steps } else { unsafe { &u64(nil) } }
				result := entry(unsafe { nil }, frame.values.data, &budget, mode, &pc,
					unexpected_packaged_runner_step, counter, 0)
				assert result == 0xffffffff && pc == 0xfffffffe
				assert budget == if mode == 0 { u64(instructions.len) } else { u64(0) }
				assert steps == if mode == 1 { u64(instructions.len) } else { u64(0) }
				assert frame.values[register_return_value].as_i32() == expected.as_i32()
			}
			frame := ExecutionContext.create(6, executable.constants, 0)
			mut budget := u64(1)
			mut pc := u32(0)
			mut slow_pc := u32(0xffffffff)
			assert entry(voidptr(&slow_pc), frame.values.data, &budget, native_limited_without_counters,
				&pc, record_packaged_runner_step, unsafe { nil }, 0) == 0xffffffff
			assert budget == 0 && slow_pc == 1
			assert os.is_file(pch) == (index == 0)
		}
	}
}

fn record_packaged_runner_step(state voidptr, pc u32) u32 {
	unsafe { *(&u32(state)) = pc }
	return 0xffffffff
}
