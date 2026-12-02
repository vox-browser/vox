module libjs

fn test_closure_keeps_initial_name_and_compiled_body_after_public_name_changes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('var key="originalClosureName",record={[key]:()=>42};record[key]', vm.realm(),
		'closure-name.js', unsafe { nil })!
	value := vm.run(mut script)!
	mut object := value.as_object()
	function := value.as_function()
	assert function is ECMAScriptFunction
	if function is ECMAScriptFunction {
		assert function.executable == unsafe { nil }
		assert sizeof(ECMAScriptFunction) <= 128
		name := object.get(mut vm, function_name_key)!.as_string()
		assert voidptr(function.inferred_name) == voidptr(name)
	}
	assert object.internal_define_own_property(mut vm, function_name_key, PropertyDescriptor{
		value: Value.from_string(vm.create_string_from_str('renamed'))
	})!
	assert object.get(mut vm, function_name_key)!.as_string().str() == 'renamed'
	assert object.internal_delete(function_name_key)
	$if gcboehm ? { gc_collect() }
	assert function.name_for_call_stack().str() == 'originalClosureName'
	assert call(mut vm, value, js_undefined(), [])!.as_i32() == 42
	if function is ECMAScriptFunction {
		body := function.executable
		assert body != unsafe { nil }
		assert call(mut vm, value, js_undefined(), [])!.as_i32() == 42
		assert voidptr(function.executable) == voidptr(body)
	}
}

fn test_closure_preserves_unchecked_utf16_name_metadata() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	mut script := Script.parse('(()=>42)', vm.realm(), 'unchecked-name.js', unsafe { nil })!
	vm.run(mut script)!
	source := script.cached_executable?
	text := utf16_string_from_ascii_without_validation([u8(0xff), 0])
	object := create_ecmascript_function(mut vm, source, 0, false, text, true)!
	function := Value.from_object(object).as_function()
	assert function.name_for_call_stack().str() == text.str()
}
