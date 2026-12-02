// SPDX-License-Identifier: BSD-2-Clause
module libjs

fn shift_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'array-shift.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions:10000})
}

fn test_shift_preserves_sparse_and_inherited_indices_and_mutates_real_length() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert shift_eval(mut vm, 'var a=[1,,3];a.shift()===1&&a.length===2&&!(0 in a)&&a[1]===3&&[].shift()===undefined')!.as_bool()
	assert shift_eval(mut vm, 'var a=Object.create({1:42});a[0]=1;a.length=2;Array.prototype.shift.call(a)===1&&a[0]===42&&a.length===1&&!Object.prototype.hasOwnProperty.call(a,"1")')!.as_bool()
}

fn test_shift_preserves_abrupt_getter_identity_before_mutation() {
	mut vm := VM.create(); create_simple_execution_context(mut vm)
	assert shift_eval(mut vm, 'var marker={},a={get 0(){throw marker},length:2},same=false;try{Array.prototype.shift.call(a)}catch(e){same=e===marker}same&&a.length===2')!.as_bool()
}

fn test_shift_keeps_packed_prefix_and_sparse_named_properties() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert shift_eval(mut vm, 'var packed=[10,20,30],first=packed.shift();first===10&&packed.length===2&&packed[0]===20&&packed[1]===30&&!(2 in packed)')!.as_bool()
	assert shift_eval(mut vm, 'var holey=[10,,30];holey.label=40;holey[4294967295]=50;var first=holey.shift();first===10&&holey.length===2&&!(0 in holey)&&holey[1]===30&&holey.label===40&&holey[4294967295]===50')!.as_bool()
	assert shift_eval(mut vm, 'var trailing=[10,20];trailing.length=8;var first=trailing.shift();first===10&&trailing.length===7&&trailing[0]===20&&!(1 in trailing)')!.as_bool()
}

fn test_shift_keeps_partial_mutation_when_a_sparse_receiver_is_non_extensible() {
	mut vm := VM.create()
	create_simple_execution_context(mut vm)
	assert shift_eval(mut vm, 'var a=[1,,3],threw=false;Object.preventExtensions(a);try{a.shift()}catch(e){threw=e instanceof TypeError}threw&&a.length===3&&!(0 in a)&&!(1 in a)&&a[2]===3')!.as_bool()
}
