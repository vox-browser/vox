// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn binding_write_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'binding-writes.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 1000000}) or {
		if is_throw_completion(err) {
			return error(thrown_value(err).as_object().error_message() or { thrown_value(err).str() })
		}
		return err
	}
}

fn test_binding_writes_resolve_captured_global_and_object_scopes() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert binding_write_eval(mut vm, 'function mk(){var c=0;return function(){c=c+1;return c}}var inc=mk();inc();inc();inc()')!.as_double() == 3
	assert binding_write_eval(mut vm, 'var g=1;let l=2;function w(){g=10;l=20}w();g+l')!.as_double() == 30
	assert binding_write_eval(mut vm, 'var o={x:1};var x=5;with(o){x=2};o.x*10+x')!.as_double() == 25
	assert binding_write_eval(mut vm, 'var p={};var y=5;with(p){y=7};y===7&&!("y" in p)')!.as_bool()
	assert binding_write_eval(mut vm, 'function s(){undeclared_sloppy=4}s();globalThis.undeclared_sloppy')!.as_double() == 4
}

fn test_binding_writes_keep_reference_and_type_errors() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert binding_write_eval(mut vm, 'function s(){"use strict";undeclared_strict=1}try{s();false}catch(e){e instanceof ReferenceError&&!("undeclared_strict" in globalThis)}')!.as_bool()
	assert binding_write_eval(mut vm, 'function t(){q=1;let q}try{t();false}catch(e){e instanceof ReferenceError}')!.as_bool()
	assert binding_write_eval(mut vm, 'const k=1;function c(){k=2}try{c();false}catch(e){e instanceof TypeError&&k===1}')!.as_bool()
	assert binding_write_eval(mut vm, 'function f(){"use strict";const z=1;try{z=2;return false}catch(e){return e instanceof TypeError&&z===1}}f()')!.as_bool()
}
