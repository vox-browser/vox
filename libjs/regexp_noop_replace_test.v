module libjs

fn test_noop_regexp_replacement_preserves_input_storage_and_last_index() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for fixture in [['aaaa','a','a'],['abc','(?:)',''],['xxx','x','x']] {
		text := vm.create_string_from_str(fixture[0])
		mut regex := create_regexp_object(mut vm,utf16_string(fixture[1]),utf16_string('g'))!
		regex.set(mut vm,regexp_last_index_key,Value.from_i32(17),.yes)!
		replace := regex.get(mut vm,PropertyName.from_symbol(vm.well_known_symbol_replace()))!
		result := call(mut vm,replace,Value.from_object(regex),[Value.from_string(text),Value.from_string(vm.create_string_from_str(fixture[2]))])!
		assert voidptr(result.as_string()) == voidptr(text)
		assert regex.get(mut vm,regexp_last_index_key)!.as_i32() == 0
	}
}

fn test_noop_regexp_replacement_keeps_changed_spans_and_observable_callbacks() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	for source in [
		'"aXaXa".replace(/a|X/g,"a")==="aaaaa"',
		'"abc".replace(/(?:)|b/g,"")==="abc"',
		'"abc".replace(/b/,"$&")==="abc"',
		'var calls=0;"aaa".replace(/a/g,()=>{calls++;return "a"})==="aaa"&&calls===3',
		'var reads="",rx={flags:"",exec(){return {get length(){reads+="l";return 1},get 0(){reads+="m";return "a"},get index(){reads+="i";return 0},get groups(){reads+="g";return undefined}}}};RegExp.prototype[Symbol.replace].call(rx,"abc","a")==="abc"&&reads==="lmig"',
	] {
		mut script := Script.parse(source,vm.realm(),'regexp-noop.js',unsafe { nil })!
		assert vm.run_with_limits(mut script,ExecutionLimits{max_instructions:100000})!.as_bool(),source
	}
}
