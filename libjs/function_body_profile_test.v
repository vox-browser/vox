module libjs

fn test_function_body_profile_is_off_without_its_variable_and_names_bodies() {
	assert !function_body_profile_enabled
	assert function_body_profile_estimate(&FunctionBodyProfile{ calls: 10, samples: 2, inclusive_instructions: 400 }) == 2000
	assert function_body_profile_estimate(&FunctionBodyProfile{ calls: 10 }) == 0
	named := &Executable{
		name: utf16_string('answer')
		source_code: SourceCode.create(utf16_string('/tmp/dir/profile.js'), utf16_string('function answer(){}'))
		bytecode_source_positions: [BytecodeSourcePosition{ start: Position{ line: 3, column: 7 } }]
	}
	assert function_body_profile_name(named) == 'answer@profile.js:3:7'
	assert function_body_profile_name(&Executable{}) == '<anonymous>@'
}
