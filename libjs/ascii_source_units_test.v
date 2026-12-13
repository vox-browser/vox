// SPDX-License-Identifier: BSD-2-Clause
module libjs

const ascii_units_function = 'function f(){ outer: for (var i=0;i<3;i++){ for(var j=0;j<3;j++){ if(j==1) continue outer; } } return i }'
const ascii_units_class = 'class K { m(){ return 1 } }'

fn ascii_units_source(comment string) string {
	return '/*' + comment + '*/\n' + ascii_units_function + '\n' + ascii_units_class + '\n' +
		'f() + "|" + f.toString() + "|" + String(K) + "|" + new K().m()'
}

// A large all-ASCII script reads function and class source text from its
// UTF-8 text once compiled; its UTF-16 copy is dropped.
fn test_large_ascii_script_drops_its_code_units() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := ascii_units_source('x'.repeat(32 * 1024))
	mut script := Script.parse(source, vm.realm(), 'ascii.js', unsafe { nil })!
	result := vm.run(mut script)!
	assert result.as_string().str() == '3|${ascii_units_function}|${ascii_units_class}|1'
	code := script.cached_executable?.source_code?
	assert code.code.len() == 0 && code.unit_count() == source.len
}

// Any non-ASCII character keeps the units: UTF-8 offsets would differ.
fn test_large_non_ascii_script_keeps_its_code_units() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := ascii_units_source('é' + 'x'.repeat(32 * 1024))
	mut script := Script.parse(source, vm.realm(), 'non-ascii.js', unsafe { nil })!
	result := vm.run(mut script)!
	assert result.as_string().str() == '3|${ascii_units_function}|${ascii_units_class}|1'
	code := script.cached_executable?.source_code?
	assert code.code.len() == source.len - 1 && code.unit_count() == code.code.len()
}

fn test_large_ascii_module_drops_its_code_units() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	source := '/*' + 'x'.repeat(32 * 1024) + '*/\nexport ' + ascii_units_function + '\nexport ' + ascii_units_class
	mut module_record := SourceTextModule.parse(source, vm.realm(), 'ascii.mjs', unsafe { nil })!
	module_record.link(mut vm)!
	assert module_record.evaluate(mut vm)!.promise.state == .fulfilled
	code := module_record.module_executable?.source_code?
	assert code.code.len() == 0 && code.unit_count() == source.len
	f := module_record.export_value(mut vm, utf16_string('f'))!
	text := call(mut vm, f.as_object().get(mut vm, PropertyName.from_str('toString'))!, f, [])!
	assert text.as_string().str() == ascii_units_function
	k := module_record.export_value(mut vm, utf16_string('K'))!
	class_text := call(mut vm, k.as_object().get(mut vm, PropertyName.from_str('toString'))!, k, [])!
	assert class_text.as_string().str() == ascii_units_class
}
