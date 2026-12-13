module libjs

fn test_bytecode_compiler_keeps_its_native_stack_reserve() {
	mut generator := BytecodeGenerator{executable: &Executable{}}
	generator.check_compile_stack()!
	assert generator.compile_stack_minimum == StackInfo.new().base + compiler_stack_reserve
	// Model a compiler entry whose current frame is already in the reserve.
	generator.compile_stack_minimum = C.vox_ak_current_frame_address() + 128 * 1024
	if _ := generator.check_compile_stack() {
		assert false, 'Bytecode compilation must stop inside the reserved stack'
	} else {
		assert err.msg() == 'LibJS bytecode compilation stack budget exceeded'
	}
}

fn test_source_stack_info_current_thread_bounds_contain_current_frame() {
	info := StackInfo.new()
	assert info.size > 0
	assert info.top > info.base
	free := info.size_free()
	assert free > 0 && free < info.size
}

fn stack_info_measure_thread_snapshot(original StackInfo) (uint, uint, uint) {
	actual := StackInfo.new()
	return original.size_free(), actual.size_free(), actual.size
}

fn test_source_stack_info_uses_actual_frame_even_for_another_thread_stack_snapshot() {
	info := StackInfo.new()
	stack_worker := spawn stack_info_measure_thread_snapshot(info)
	from_original, from_current, current_size := stack_worker.wait()
	// Source size_free is raw unsigned frame-address subtraction. It does not
	// turn an out-of-range frame into zero by consulting top/size metadata.
	assert from_original > 0
	assert from_current > 0 && from_current < current_size
	assert info.top == info.base + info.size
}
