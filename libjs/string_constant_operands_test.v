module libjs

import os
import rand

fn test_string_constant_layout_policy_changes_bytecode_cache_identity() {
	flag := 'VOX_LIBJS_REUSE_STRING_CONSTANT_OPERANDS'
	original := os.getenv_opt(flag)
	defer {
		if value := original { os.setenv(flag, value, true) }
		else { os.unsetenv(flag) }
	}
	os.setenv(flag, '0', true)
	separate := code_cache_settings_identity()
	os.setenv(flag, '1', true)
	assert code_cache_settings_identity() != separate
}

fn test_string_constants_reuse_property_names_and_literals_in_native_cache() {
	directory := os.join_path(os.temp_dir(), 'vox-constant-strings-' + rand.uuid_v4())
	defer { os.rmdir_all(directory) or {} }
	for visit in 0 .. 2 {
		mut vm := VM.create()
		create_simple_execution_context(mut vm)
		vm.profile_native_code()!
		defer { vm.close_native_code() or {} }
		vm.diagnose_native_code(true)!
		mut script := Script.parse(r'
			function probe(object) {
				const first = "axa", collision = "aba", again = "axa";
				const preserved = "\ud800";
				return object.word === "word" && object?.word === "word" &&
					first === again && first !== collision && preserved === "\ud800";
			}
			if (!probe({word: "word"})) throw 0;
			probe;
		', vm.realm(), 'string-constant-operands.js', unsafe { nil })!
		assert vm.run(mut script)!.is_function()
		activity := vm.diagnose_native_code(false)!
		assert (activity.reused_string_constant_operands > 0) == reuse_string_constant_operands
		stats := vm.compile_native_code(directory,
			if visit == 0 { '/usr/bin/clang' } else { '/usr/bin/false' }, 1)!
		assert stats.cache_hit == (visit == 1)
		vm.diagnose_native_code(true)!
		mut check := Script.parse('probe({word: "word"}) && !probe({word: "other"})',
			vm.realm(), 'string-constant-check.js', unsafe { nil })!
		assert vm.run(mut check)!.as_bool()
		assert vm.diagnose_native_code(false)!.entries == 2
	}
}

fn test_string_constant_reuse_preserves_unchecked_byte_and_utf16_forms() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut generator := BytecodeGenerator{executable: &Executable{}}
	unchecked := utf16_string_from_ascii_without_validation([u8(0xff), 0])
	plain := Utf16String.from_slice(unchecked.code_units())
	a := generator.string_constant(mut vm, unchecked, true)
	b := generator.string_constant(mut vm, plain, true)
	assert a.index() != b.index()
	assert generator.executable.constants[a.index()].as_string().str().bytes() == [u8(0xff), 0]
	assert generator.executable.constants[b.index()].as_string().str() == plain.str()
	assert (generator.string_constant(mut vm, plain, false).index() == b.index()) == reuse_string_constant_operands
	c := generator.string_constant(mut vm, unchecked, false)
	assert c.index() != a.index() && c.index() != b.index()
	first := generator.string_constant(mut vm, utf16_string('axa'), true)
	collision := generator.string_constant(mut vm, utf16_string('aba'), true)
	assert first.index() != collision.index()
	assert generator.executable.constants[first.index()].as_string().str() == 'axa'
	assert generator.executable.constants[collision.index()].as_string().str() == 'aba'
}
