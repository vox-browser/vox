module libjs

fn test_native_function_profile_is_off_without_its_variable() {
	assert !native_function_profile_enabled
	assert native_function_profile_estimate(&NativeFunctionProfile{ calls: 10, samples: 2, inclusive_instructions: 400 }) == 2000
	assert native_function_profile_estimate(&NativeFunctionProfile{ calls: 10 }) == 0
}
