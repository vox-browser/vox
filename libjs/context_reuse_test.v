module libjs

@[heap]
struct ReuseCapture {
mut:
	frames []&ExecutionContext
	views  [][]Value
}

fn test_release_body_frame_leaves_the_caller_and_unwinds_extra_frames() {
	mut stack := InterpreterStack.new()
	mut caller := stack.allocate(0, [], 1) or { panic('caller') }
	caller.set_argument(0, Value.from_i32(41))
	mark := stack.top()
	mut first := stack.allocate_reusable(6, [], 1) or { panic('single body frame') }
	first.set_argument(0, Value.from_i32(42))
	stack.release_body_frame(mut first, mark)
	assert stack.top() == mark && stack.depth() == 1
	assert !first.stack_allocated && first.argument(0).is_undefined()

	mut second := stack.allocate_reusable(6, [], 1) or { panic('reused body frame') }
	assert voidptr(second) == voidptr(first)
	extra := stack.allocate(0, [], 0) or { panic('extra frame') }
	stack.release_body_frame(mut second, mark)
	assert stack.top() == mark && stack.depth() == 1
	assert !second.stack_allocated && !extra.stack_allocated
	assert caller.stack_allocated && caller.argument(0).as_double() == 41
	stack.deallocate(0)
}

fn test_reused_contexts_reset_layout_values_flags_and_assign_fresh_ids() {
	set_context_reuse_for_testing(true)
	mut stack := InterpreterStack.new()
	mark := stack.top()
	mut first := stack.allocate_reusable(6, [Value.from_i32(7)], 2) or { panic('first') }
	identity := voidptr(first)
	value_storage := first.values.data
	id := first.frame_id
	first.values[5] = Value.from_i32(99)
	first.set_argument(0, Value.from_i32(42))
	first.this_value = Value.from_i32(80)
	first.program_counter = 99
	first.frame_initialized = true
	snapshot := first.copy()
	stack.deallocate(mark)
	assert stack.depth() == 0 && stack.recycled.len == 1
	assert first.this_value == none && first.program_counter == 0 && !first.frame_initialized
	second := stack.allocate_reusable(5, [Value.from_i32(21), Value.from_i32(22)], 2) or { panic('second') }
	assert voidptr(second) == identity && second.frame_id > id
	assert second.values.data == value_storage
	for index in 0 .. 5 {
		assert second.values[index].is_special_empty_value()
	}
	assert second.values[5].as_double() == 21 && second.values[6].as_double() == 22
	assert second.argument(0).is_undefined() && second.argument(1).is_undefined()
	assert snapshot.argument(0).as_double() == 42 && snapshot.values[5].as_double() == 99
	stack.deallocate(mark)
}

fn test_public_allocations_and_argument_views_keep_independent_lifetimes() {
	mut stack := InterpreterStack.new()
	mut public_frame := stack.allocate(0, [], 1) or { panic('public') }
	public_frame.set_argument(0, Value.from_i32(41))
	stack.deallocate(0)
	assert public_frame.argument(0).as_double() == 41 && stack.recycled.len == 0
	mut borrowed := stack.allocate_reusable(0, [], 1) or { panic('borrowed') }
	borrowed.set_argument(0, Value.from_i32(42))
	values := borrowed.arguments()
	stack.deallocate(0)
	replacement := stack.allocate_reusable(0, [], 1) or { panic('replacement') }
	assert voidptr(replacement) != voidptr(borrowed) && values[0].as_double() == 42
	assert public_frame.argument(0).as_double() == 41
	stack.deallocate(0)
}

fn test_reused_contexts_use_larger_backing_with_exact_logical_boundaries() {
	mut stack := InterpreterStack.new()
	mut wide := stack.allocate_reusable(6, [Value.from_i32(1)], 3) or { panic('wide') }
	wide.set_argument(2, Value.from_i32(42))
	frame := voidptr(wide)
	backing := wide.values.data
	stack.deallocate(0)
	mut short := stack.allocate_reusable(5, [Value.from_i32(2)], 2) or { panic('short') }
	assert voidptr(short) == frame && short.values.data == backing
	assert short.values.len == 8 && short.values.cap == 10
	assert stack.top() == frame_size_in_bytes(8) && stack.recycled_bytes == 0
	assert short.values[5].as_double() == 2 && short.argument(0).is_undefined()
	short.set_argument(1, Value.from_i32(99))
	stack.deallocate(0)
	assert stack.recycled_bytes == frame_size_in_bytes(10)
	again := stack.allocate_reusable(6, [Value.from_i32(3)], 3) or { panic('again') }
	assert voidptr(again) == frame && again.values.data == backing && again.values.len == 10
	assert again.values[6].as_double() == 3
	assert again.argument(0).is_undefined() && again.argument(2).is_undefined()
	stack.deallocate(0)
}

fn test_native_callbacks_can_retain_public_contexts_and_value_views() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut capture := &ReuseCapture{}
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype, fn [mut capture] (mut vm VM) !Value {
		frame := vm.running_execution_context()
		capture.frames << frame
		capture.views << frame.arguments()
		return vm.argument(0)
	}, 1, PropertyName.from_str('capture'), none)
	assert call(mut vm, Value.from_object(function.object), js_undefined(), [Value.from_i32(42)])!.as_double() == 42
	assert call(mut vm, Value.from_object(function.object), js_undefined(), [Value.from_i32(99)])!.as_double() == 99
	assert capture.frames.len == 2 && voidptr(capture.frames[0]) != voidptr(capture.frames[1])
	assert capture.frames[0].frame_id != capture.frames[1].frame_id
	assert capture.frames[0].argument(0).as_double() == 42 && capture.views[0][0].as_double() == 42
	assert !capture.frames[0].stack_allocated && !capture.frames[1].stack_allocated
}

fn test_public_stack_walk_preserves_parent_locals_after_return() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut capture := &ReuseCapture{}
	function := NativeFunction.create(mut vm, vm.realm(), vm.realm().function_prototype, fn [mut capture] (mut vm VM) !Value {
		if capture.frames.len == 0 {
			capture.frames = vm.execution_contexts_top_to_bottom()
			for frame in capture.frames {
				if executable := frame.executable {
					if executable.local_variable_names.len > 0 {
						capture.views << frame.local_variables()
					}
				}
			}
		}
		return js_undefined()
	}, 0, PropertyName.from_str('probe'), none)
	mut global := vm.get_global_object()
	global.define_direct_property(PropertyName.from_str('probe'), Value.from_object(function.object), 7)
	mut script := Script.parse('function f(x){probe();return x}f(42)', vm.realm(), 'reuse-stack.js', unsafe { nil })!
	assert vm.run(mut script)!.as_double() == 42
	mut again := Script.parse('f(99)', vm.realm(), 'reuse-again.js', unsafe { nil })!
	assert vm.run(mut again)!.as_double() == 99
	assert capture.views.len > 0 && capture.views[0][0].as_double() == 42
	for frame in capture.frames {
		assert frame.exposed
	}
}

fn test_context_pool_bounds_and_stack_exhaustion_remain_enforced() {
	mut stack := InterpreterStack.new()
	for count in 0 .. 70 {
		assert stack.allocate_reusable(u32(count), [], 0) != none
	}
	stack.deallocate(0)
	assert stack.recycled.len <= reusable_context_count_limit && stack.recycled_bytes <= reusable_context_bytes_limit
	before := stack.recycled_bytes
	oversized_values := u32(reusable_context_bytes_limit / uint(sizeof(Value)) + 1)
	assert frame_size_in_bytes(oversized_values) > reusable_context_bytes_limit
	assert stack.allocate_reusable(oversized_values, [], 0) != none
	empty_before := stack.empty_frames.len
	stack.deallocate(0)
	assert stack.recycled_bytes == before
	assert stack.empty_frames.len == empty_before + if drop_evicted_frame_records { 0 } else { 1 }
	assert stack.allocate_reusable(1 << 20, [], 0) == none
	assert stack.depth() == 0 && stack.top() == 0
}

fn test_context_pool_admits_new_layouts_after_saturation() {
	mut stack := InterpreterStack.new()
	for count in 0 .. reusable_context_count_limit + 2 {
		assert stack.allocate_reusable(u32(count), [], 0) != none
		stack.deallocate(0)
	}
	diagnose_context_reuse_for_testing(true)
	assert stack.allocate_reusable(u32(reusable_context_count_limit + 1), [], 0) != none
	activity := diagnose_context_reuse_for_testing(false)
	assert activity.reused == 1 && activity.allocated == 0
	stack.deallocate(0)
	assert stack.recycled.len <= reusable_context_count_limit && stack.recycled_bytes <= reusable_context_bytes_limit
}

fn test_context_pool_removal_keeps_reuse_and_eviction_order() {
	mut stack := InterpreterStack.new()
	mut frames := []&ExecutionContext{}
	// Two equal capacities surround a different layout. Take the newest
	// exact match first, then remove the older match from the middle.
	for count in [u32(30), 20, 10, 20, 6] {
		frames << (stack.allocate_reusable(count, [], 0) or { panic('frame') })
	}
	stack.deallocate(0)
	first := stack.allocate_reusable(20, [], 0) or { panic('first reuse') }
	second := stack.allocate_reusable(20, [], 0) or { panic('second reuse') }
	assert voidptr(first) == voidptr(frames[1]) && voidptr(second) == voidptr(frames[3])
	assert stack.recycled.len == 3
	assert voidptr(stack.recycled[0].context) == voidptr(frames[4])
	assert voidptr(stack.recycled[1].context) == voidptr(frames[2])
	assert voidptr(stack.recycled[2].context) == voidptr(frames[0])
	assert stack.recycled_bytes == frame_size_in_bytes(6) + frame_size_in_bytes(10) + frame_size_in_bytes(30)
	stack.evict_recycled_context()
	assert stack.recycled.len == 2
	assert voidptr(stack.recycled[0].context) == voidptr(frames[2])
	assert voidptr(stack.recycled[1].context) == voidptr(frames[0])
	assert stack.recycled_bytes == frame_size_in_bytes(10) + frame_size_in_bytes(30)
	if direct_recycled_frame_removal {
		unsafe {
			entries := &RecycledFrame(stack.recycled.data)
			for index in stack.recycled.len .. frames.len {
				assert entries[index].context == nil && entries[index].capacity == 0
			}
		}
	}
}

fn test_context_pool_capacity_lookup_preserves_best_fit_and_ties() {
	mut stack := InterpreterStack.new()
	mut frames := []&ExecutionContext{}
	for count in [u32(18), 20, 18, 22, 6] {
		frames << (stack.allocate_reusable(count, [], 0) or { panic('frame') })
	}
	stack.deallocate(0)
	assert stack.find_recycled_context(24) == -1
	assert stack.find_recycled_context(11) == -1
	first := stack.allocate_reusable(16, [], 0) or { panic('first best fit') }
	second := stack.allocate_reusable(16, [], 0) or { panic('second best fit') }
	assert voidptr(first) == voidptr(frames[0])
	assert voidptr(second) == voidptr(frames[2])
	stack.evict_recycled_context()
	assert stack.find_recycled_context(6) == -1
	third := stack.allocate_reusable(17, [], 0) or { panic('third best fit') }
	assert voidptr(third) == voidptr(frames[1])
	assert stack.find_recycled_context(17) == -1
	stack.deallocate(0)
	assert stack.recycled.len == 4
	for entry in stack.recycled {
		assert entry.capacity == u64(entry.context.values.cap)
	}
	assert voidptr(stack.recycled[stack.find_recycled_context(16)].context) == voidptr(frames[0])
}

fn test_context_pool_keeps_cached_call_environments_in_vm_roots() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mark := vm.interpreter_stack_.top()
	mut frame := vm.interpreter_stack_.allocate_reusable(8, [], 0) or { panic('frame') }
	environment := vm.obtain_call_environment(mut frame, none)
	vm.interpreter_stack_.deallocate(mark)
	assert vm.interpreter_stack_.recycled.len == 1
	assert voidptr(vm.interpreter_stack_.recycled[0].context.cached_call_environment?) == voidptr(environment)
	mut roots := HeapRoots{}
	vm.gather_roots(mut roots)
	assert roots.contains(voidptr(environment))
}

fn test_evicted_frame_record_accepts_a_new_layout_without_reusing_exposed_values() {
	mut stack := InterpreterStack.new()
	for _ in 0 .. reusable_context_count_limit {
		assert stack.allocate_reusable(6, [], 1) != none
	}
	mut oldest := stack.allocate_reusable(5, [Value.from_i32(7)], 8192) or { panic('oldest') }
	oldest.set_argument(0, Value.from_i32(41))
	oldest.program_counter = 81
	old_id := oldest.frame_id
	old_data := oldest.values.data

	mut exposed := stack.allocate_reusable(5, [], 1) or { panic('exposed') }
	exposed.set_argument(0, Value.from_i32(42))
	view := exposed.arguments()
	stack.deallocate(0)
	assert stack.recycled.len == reusable_context_count_limit
	assert stack.empty_frames.len == if drop_evicted_frame_records { 0 } else { 1 }
	assert view[0].as_i32() == 42 && !exposed.stack_allocated

	replacement := stack.allocate_reusable(7, [Value.from_i32(21), Value.from_i32(22)], 2) or {
		panic('replacement')
	}
	assert (voidptr(replacement) == voidptr(oldest)) == !drop_evicted_frame_records
	assert replacement.values.data != old_data && replacement.frame_id > old_id
	assert replacement.program_counter == 0 && replacement.yield_continuation == no_yield_continuation
	assert replacement.values.len == 11 && replacement.values.cap == 11
	assert replacement.values[4].is_special_empty_value()
	assert replacement.values[7].as_i32() == 21 && replacement.values[8].as_i32() == 22
	assert replacement.argument(0).is_undefined() && replacement.argument(1).is_undefined()
	assert view[0].as_i32() == 42 && stack.top() == frame_size_in_bytes(11)
	stack.deallocate(0)
}

fn test_saved_stacks_and_trace_records_keep_contexts_stable() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut stack := vm.interpreter_stack()
	mut saved := stack.allocate_reusable(0, [], 1) or { panic('saved') }
	saved.set_argument(0, Value.from_i32(42))
	saved.program_counter = 17
	vm.push_execution_context_checked(mut saved)!
	vm.save_execution_context_stack()
	assert saved.exposed
	vm.restore_execution_context_stack()
	vm.pop_current_context()
	stack.deallocate(0)
	assert saved.argument(0).as_double() == 42 && saved.program_counter == 17
	mut traced := stack.allocate_reusable(0, [], 1) or { panic('traced') }
	traced.set_argument(0, Value.from_i32(99))
	vm.push_execution_context_checked(mut traced)!
	trace := vm.stack_trace()
	vm.pop_current_context()
	stack.deallocate(0)
	replacement := stack.allocate_reusable(0, [], 1) or { panic('replacement') }
	assert voidptr(replacement) != voidptr(traced)
	assert trace[0].execution_context.argument(0).as_double() == 99
	stack.deallocate(0)
}

fn test_public_pop_and_local_views_are_escape_barriers() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut stack := vm.interpreter_stack()
	mut frame := stack.allocate_reusable(6, [], 0) or { panic('frame') }
	frame.values[5] = Value.from_i32(42)
	vm.push_execution_context_checked(mut frame)!
	retained := vm.pop_execution_context()
	stack.deallocate(0)
	assert retained.values[5].as_double() == 42
	mut locals_frame := stack.allocate_reusable(6, [], 0) or { panic('locals') }
	locals_frame.executable = &Executable{ registers_and_locals_count: 6, local_index_base: 5, local_variable_names: [utf16_string('x')] }
	locals_frame.values[5] = Value.from_i32(99)
	locals := locals_frame.local_variables()
	stack.deallocate(0)
	replacement := stack.allocate_reusable(6, [], 0) or { panic('replacement') }
	assert voidptr(replacement) != voidptr(locals_frame) && locals[0].as_double() == 99
	assert retained.values[5].as_double() == 42
	stack.deallocate(0)
}
