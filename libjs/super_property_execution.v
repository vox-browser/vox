// SPDX-License-Identifier: BSD-2-Clause
module libjs

@[heap]
struct SuperPropertyBase {
	value_tag ValueTag = .super_reference
	base Value
	receiver Value
}

// ResolveThisBinding precedes computed-key evaluation, then GetSuperBase reads
// the home object's current prototype. Later getters/RHS code cannot redirect
// the saved base or receiver.
fn resolve_super_reference(mut vm VM, receiver Value) !Value {
	environment := find_this_environment(vm)
	if environment is FunctionEnvironment {
		if !environment.has_super_binding() { return vm.throw_error(.reference_error, 'Super property requires a method home object') }
		record := &SuperPropertyBase{base: environment.get_super_base_checked(mut vm)!, receiver: receiver}
		return value_from_cell(voidptr(record))
	}
	return vm.throw_error(.reference_error, 'Super property requires a function environment')
}

fn super_property_base(mut vm VM, value Value) !&SuperPropertyBase {
	if value.tag() != .super_reference { return vm.throw_error(.internal_error, 'Invalid super property reference') }
	return unsafe { &SuperPropertyBase(value.cell()) }
}
