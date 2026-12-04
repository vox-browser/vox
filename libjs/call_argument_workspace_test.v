module libjs

import platform

fn test_array_like_arguments_keep_getter_order_and_release_workspaces_after_throws() {
	defer { set_call_argument_workspaces_for_testing(true) }
	for enabled in [false, true] {
		set_call_argument_workspaces_for_testing(enabled)
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		mut script := Script.parse('
			function add(a,b){return this.base+a+b}
			var reads="", receiver={base:1};
			var args={
				get length(){reads+="L";return 2},
				get 0(){reads+="A";this[1]=Reflect.apply(add,receiver,[2,3]);return 35},
				1:0
			};
			var result=add.apply(receiver,args);
			var packed=Reflect.apply(add,receiver,[17,24]);
			var tail=[17];
			tail.length=2;
			Object.setPrototypeOf(tail,{get 1(){reads+="T";tail[0]=0;return 24}});
			var afterTail=Reflect.apply(add,receiver,tail);
			var sparse=[17,,0];
			Object.setPrototypeOf(sparse,{get 1(){reads+="B";sparse[2]=24;return 0}});
			var afterHole=(function(a,b,c){return a+b+c+1}).apply(null,sparse);
			var reordered=[];
			reordered[1]=24;
			reordered[0]=17;
			var afterReorder=add.apply(receiver,reordered);
			function mapped(a,b){a=17;return add.apply(receiver,arguments)}
			var caught=false;
			try { Reflect.apply(add,receiver,{length:2,0:{},get 1(){throw 42}}) }
			catch(e){caught=e===42}
			var overLimit=false;
			try { add.apply(receiver,{length:4294967296,get 0(){reads+="!"}}) }
			catch(e){overLimit=true}
			var long=(function(){return arguments[8]}).apply(null,[0,1,2,3,4,5,6,7,42]);
			result===42&&packed===42&&afterTail===42&&afterHole===42&&afterReorder===42&&mapped(0,24)===42
				&&reads==="LATB"&&caught&&overLimit&&long===42
				&&Reflect.apply(add,receiver,[17,24])===42;
		', vm.realm(), 'array-like-workspace.js', unsafe { nil })!
		assert vm.run(mut script)!.as_bool()
		stack := vm.interpreter_stack()
		assert stack.call_argument_depth == 0
		for workspace in stack.call_argument_workspaces {
			assert workspace.values.all(it.is_undefined())
		}
	}
}

fn test_call_argument_workspaces_do_not_accumulate_per_call_buffers() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn (mut vm VM) !Value { return vm.argument(0) }, 1, PropertyName.from_str('pass'), none)
	target := Value.from_object(function.object)
	executable := &Executable{registers_and_locals_count: 6,
		constants: [Value.from_i32(42)], instructions: [Instruction{op: .call, arguments: InstructionArguments{len: 1}}],
		argument_operands: [Operand.constant(0)]}
	mut frame := ExecutionContext.create(6, executable.constants, 0)
	frame.realm = vm.realm()
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context(); set_call_argument_workspaces_for_testing(true) }
	for enabled in [false, true] {
		set_call_argument_workspaces_for_testing(enabled)
		assert vm.execute_call_instruction(&executable.instructions[0], executable, target, js_undefined())!.as_i32() == 42
		before := platform.thread_arena_usage().used
		for _ in 0 .. 10000 {
			assert vm.execute_call_instruction(&executable.instructions[0], executable, target, js_undefined())!.as_i32() == 42
		}
		$if prealloc {
			growth := platform.thread_arena_usage().used - before
			if enabled { assert growth < 4096, 'argument call retained ${growth} bytes' }
			// The control still copies each argument list (64 B per call after
			// smaller array and string headers).
			else { assert growth >= 10000 * 32, 'control retained only ${growth} bytes' }
		}
	}
}

fn test_call_argument_workspaces_preserve_nested_calls_retained_views_and_owning_fallbacks() {
	for enabled in [false, true] {
		set_call_argument_workspaces_for_testing(enabled)
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		vm.diagnose_native_code(true)!
		mut script := Script.parse('function pass(x){return arguments}function add(x,y){return x+y}var a=pass(41),b=pass(42);var held;var proxy=new Proxy(function(){},{apply(t,r,args){held=args;return args[0]}});proxy(43);var threw=false;try{(function(x){throw x})(44)}catch(e){threw=e===44}function many(a,b,c,d,e,f,g,h,i){return i}a[0]===41&&b[0]===42&&add(add(20,20),2)===42&&held[0]===43&&threw&&many(1,2,3,4,5,6,7,8,9)===9',
			vm.realm(), 'stack-arguments.js', unsafe { nil })!
		assert vm.run(mut script)!.as_bool()
		activity := vm.diagnose_native_code(false)!
		assert (activity.argument_workspace_calls > 0) == enabled
		assert (activity.stack_argument_snapshots > 0) == (enabled && stack_argument_snapshots_enabled
			&& !checked_interpreter_operands)
		assert vm.interpreter_stack().depth() == 0
	}
	set_call_argument_workspaces_for_testing(true)
}

fn test_adjacent_call_arguments_borrow_only_initialized_live_registers() {
	executable := &Executable{
		registers_and_locals_count: 8
		constants: [Value.from_i32(99)]
	}
	mut frame := ExecutionContext.create(8, executable.constants, 0)
	frame.values[5] = Value.from_i32(11)
	frame.values[6] = Value.from_i32(31)
	frame.values[7] = js_special_empty_value()
	regs := [Operand.register(5), Operand.register(6)]
	arguments := frame.adjacent_call_registers(executable, regs) or { panic('Expected adjacent registers') }
	assert arguments.data == unsafe { voidptr(&frame.values[5]) }
	assert arguments[0].as_i32() == 11 && arguments[1].as_i32() == 31
	assert frame.adjacent_call_registers(executable, [regs[1], regs[0]]) == none
	assert frame.adjacent_call_registers(executable, [regs[1], Operand.register(7)]) == none
	assert frame.adjacent_call_registers(executable, [Operand.constant(0)]) == none
	assert frame.adjacent_call_registers(executable, [Operand.register(8)]) == none
	frame.exposed = true
	assert frame.adjacent_call_registers(executable, regs) == none
}

fn test_argumentless_native_calls_skip_workspaces_with_an_exposed_caller() {
	set_call_argument_workspaces_for_testing(true)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn (mut vm VM) !Value {
			assert vm.argument_count() == 0
			assert vm.argument(0).is_undefined()
			return vm.this_value()
		}, 0, PropertyName.from_str('receiver'), none)
	executable := &Executable{registers_and_locals_count: 5, instructions: [Instruction{op: .call}]}
	mut frame := ExecutionContext.create(5, []Value{}, 0)
	frame.realm = vm.realm()
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	for exposed in [false, true] {
		frame.exposed = exposed
		result := vm.execute_call_instruction(&executable.instructions[0], executable,
			Value.from_object(function.object), Value.from_i32(42))!
		assert result.as_i32() == 42
		assert vm.interpreter_stack().call_argument_workspaces.len == 0
		assert vm.interpreter_stack().call_argument_depth == 0
	}
}

fn test_single_call_argument_borrows_any_initialized_slot_from_a_private_frame() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn (mut vm VM) !Value { return vm.argument(0) }, 1, PropertyName.from_str('pass'), none)
	target := Value.from_object(function.object)
	executable := &Executable{
		registers_and_locals_count: 8
		local_index_base: 6
		local_variable_names: [utf16_string('local')]
		constants: [Value.from_i32(43)]
		argument_operands: [Operand.register(5), Operand.local(0), Operand.constant(0),
			Operand.argument(0), Operand.register(7)]
	}
	mut frame := ExecutionContext.create(8, executable.constants, 1)
	frame.realm = vm.realm()
	frame.values[5] = Value.from_i32(41)
	frame.values[6] = Value.from_i32(42)
	frame.values[7] = js_special_empty_value()
	frame.set_argument(0, js_undefined())
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	vm.profile_native_code()!
	for exposed in [false, true] {
		frame.exposed = exposed
		vm.diagnose_native_code(true)!
		for index, expected in [Value.from_i32(41), Value.from_i32(42), Value.from_i32(43), js_undefined()] {
			instruction := &Instruction{op: .call, arguments: InstructionArguments{offset: u32(index), len: 1}}
			result := vm.execute_call_instruction(instruction, executable, target, js_undefined())!
			assert same_value(result, expected)
		}
		invalid := &Instruction{op: .call, arguments: InstructionArguments{offset: 4, len: 1}}
		vm.execute_call_instruction(invalid, executable, target, js_undefined()) or {
			assert is_throw_completion(err)
			assert vm.interpreter_stack().call_argument_depth == 0
			activity := vm.diagnose_native_code(false)!
			want_borrowed := !exposed && single_call_argument_slot_enabled && !checked_interpreter_operands
			assert activity.single_call_arguments_borrowed == if want_borrowed { u64(4) } else { u64(0) }
			continue
		}
		assert false, 'Expected the single argument slot to reject its uninitialized value'
	}
}

fn test_two_call_arguments_preserve_order_and_repeated_slots() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn (mut vm VM) !Value {
			return Value.from_i32(vm.this_value().as_i32() + 10 * vm.argument(0).as_i32() + vm.argument(1).as_i32())
		}, 2, PropertyName.from_str('combine'), none)
	target := Value.from_object(function.object)
	executable := &Executable{
		registers_and_locals_count: 7
		local_index_base: 6
		local_variable_names: [utf16_string('local')]
		constants: [Value.from_i32(3)]
		argument_operands: [Operand.register(5), Operand.local(0), Operand.argument(0), Operand.constant(0),
			Operand.local(0), Operand.local(0), Operand.register(5), Operand.register(0)]
	}
	mut frame := ExecutionContext.create(7, executable.constants, 1)
	frame.realm = vm.realm()
	frame.values[5] = Value.from_i32(1)
	frame.values[6] = Value.from_i32(2)
	frame.values[0] = js_special_empty_value()
	frame.set_argument(0, Value.from_i32(4))
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	vm.profile_native_code()!
	for exposed in [false, true] {
		frame.exposed = exposed
		vm.diagnose_native_code(true)!
		for index, expected in [112, 143, 122] {
			instruction := &Instruction{op: .call, arguments: InstructionArguments{offset: u32(index * 2), len: 2}}
			result := vm.execute_call_instruction(instruction, executable, target, Value.from_i32(100))!
			assert result.as_i32() == expected
		}
		invalid := &Instruction{op: .call, arguments: InstructionArguments{offset: 6, len: 2}}
		vm.execute_call_instruction(invalid, executable, target, Value.from_i32(100)) or {
			assert is_throw_completion(err)
			assert vm.interpreter_stack().call_argument_depth == 0
			activity := vm.diagnose_native_code(false)!
			eligible := !exposed && !checked_interpreter_operands && stack_argument_snapshots_enabled
				&& direct_two_call_arguments
			assert activity.direct_two_call_arguments == if eligible { u64(3) } else { u64(0) }
			continue
		}
		assert false, 'Expected the uninitialized second argument to be rejected'
	}
}

fn test_call_argument_workspace_pool_is_bounded_and_releases_references() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut stack := vm.interpreter_stack()
	value := Value.from_object(Object.create(vm.realm(), none))
	mut buffers := []&CallArgumentWorkspace{}
	for _ in 0 .. call_argument_workspace_limit + 5 {
		mut buffer := stack.acquire_call_argument_workspace()
		for index in 0 .. call_argument_workspace_capacity {
			assert buffer.values[index].is_undefined()
			buffer.values[index] = value
		}
		buffers << buffer
	}
	assert stack.call_argument_workspaces.len == call_argument_workspace_limit
	assert vm.heap_roots().contains(value.cell())
	for index := buffers.len - 1; index >= 0; index-- {
		mut buffer := buffers[index]
		stack.release_call_argument_workspace(mut buffer, call_argument_workspace_capacity)
		for item in buffer.values { assert item.is_undefined() }
	}
	assert stack.call_argument_depth == 0
	assert !vm.heap_roots().contains(value.cell())
	mut reused := stack.acquire_call_argument_workspace()
	assert voidptr(reused) == voidptr(buffers[0])
	for item in reused.values { assert item.is_undefined() }
	stack.release_call_argument_workspace(mut reused, 0)
}

fn test_call_argument_workspace_clears_slots_after_operand_error() {
	set_call_argument_workspaces_for_testing(true)
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype,
		fn (mut vm VM) !Value { return js_undefined() }, 2, PropertyName.from_str('callee'), none)
	executable := &Executable{
		registers_and_locals_count: 6
		constants: [Value.from_object(Object.create(vm.realm(), none))]
		instructions: [
			Instruction{op: .call, arguments: InstructionArguments{len: 2}},
		]
		argument_operands: [Operand.constant(0), Operand.register(5)]
	}
	mut frame := ExecutionContext.create(6, executable.constants, 0)
	frame.realm = vm.realm()
	frame.values[5] = js_special_empty_value()
	vm.push_execution_context_checked(mut frame)!
	defer { vm.pop_execution_context() }
	for exposed in [false, true] {
		frame.exposed = exposed
		vm.execute_call_instruction(&executable.instructions[0], executable,
			Value.from_object(function.object), js_undefined()) or {
			assert is_throw_completion(err)
			stack := vm.interpreter_stack()
			assert stack.call_argument_depth == 0
			if exposed || !stack_argument_snapshots_enabled || checked_interpreter_operands {
				assert stack.call_argument_workspaces.len == 1
				for value in stack.call_argument_workspaces[0].values { assert value.is_undefined() }
			} else {
				assert stack.call_argument_workspaces.len == 0
			}
			continue
		}
		assert false, 'Expected the second operand to reject an uninitialized value'
	}
}
