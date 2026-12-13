module libjs

import os

const borrow_bound_call_arguments = os.getenv('VOX_LIBJS_BORROW_BOUND_CALL_ARGUMENTS') != '0'

// Runtime/BoundFunction.{h,cpp}: BoundFunctionCreate, [[Call]] and [[Construct]]. The native
// target owns callee-frame allocation in this port. Only targets that copy
// their arguments can borrow the prefix or a temporary concatenation.
@[heap]
pub struct BoundFunction {
pub:
	object                &Object
	bound_target_function &Object
	bound_this            Value
	bound_arguments       []Value
}

pub fn BoundFunction.create(realm &Realm, target &Object, bound_this Value, arguments []Value) &BoundFunction {
	assert target.callable() != none
	return bound_function_with_prototype(realm, target, bound_this, arguments, target.internal_get_prototype_of())
}

fn bound_function_with_prototype(realm &Realm, target &Object, bound_this Value, arguments []Value, prototype ?&Object) &BoundFunction {
	mut object := Object.create_callable(realm, prototype, false)
	function := &BoundFunction{
		object:                object
		bound_target_function: target
		bound_this:            bound_this
		bound_arguments:       arguments.clone()
	}
	object.set_callable(FunctionObject(function))
	object.mut_slots().bound_function = function
	if Value.from_object(target).is_constructor() { object.mut_function_slots().constructor = ConstructorFunction(function) }
	return function
}

pub fn (function &BoundFunction) realm() ?&Realm {
	// BoundFunction inherits FunctionObject's null realm; GetFunctionRealm
	// separately follows [[BoundTargetFunction]] when the operation needs it.
	return none
}

pub fn (function &BoundFunction) name_for_call_stack() Utf16String {
	return Value.from_object(function.bound_target_function).as_function().name_for_call_stack()
}

pub fn (mut function BoundFunction) internal_call(mut vm VM, this_value Value, arguments []Value) !Value {
	object := function.bound_target_function
	mut target := Value.from_object(object).as_function()
	if borrow_bound_call_arguments && object.exotic_slots.proxy_object == none {
		prefix := function.bound_arguments
		count := u64(prefix.len) + u64(arguments.len)
		if (prefix.len == 0 || arguments.len == 0
			|| (stack_argument_snapshots_enabled && count <= call_argument_workspace_capacity))
			&& callable_copies_arguments(target) {
			if mut tier := vm.native_tier {
				if tier.diagnostics { tier.activity.borrowed_bound_call_arguments++ }
			}
			if prefix.len == 0 { return target.internal_call(mut vm, function.bound_this, arguments) }
			if arguments.len == 0 { return target.internal_call(mut vm, function.bound_this, prefix) }
			snapshot := unsafe { &Value(C.alloca(uint(count) * uint(sizeof(Value)))) }
			unsafe {
				vmemcpy(snapshot, prefix.data, prefix.len * int(sizeof(Value)))
				vmemcpy(snapshot + prefix.len, arguments.data, arguments.len * int(sizeof(Value)))
			}
			return target.internal_call(mut vm, function.bound_this,
				unsafe { borrow_argument_values(snapshot, int(count)) })
		}
	}
	mut combined := function.bound_arguments.clone()
	combined << arguments
	return target.internal_call(mut vm, function.bound_this, combined)
}

pub fn (function &BoundFunction) has_constructor() bool {
	return Value.from_object(function.bound_target_function).is_constructor()
}

// [[Construct]] concatenates the same captured prefix as [[Call]], ignores
// [[BoundThis]], and substitutes the target only when newTarget is this bound
// record. Forwarding preserves the target's realm and owns no extra context.
pub fn (mut function BoundFunction) internal_construct(mut vm VM, arguments []Value, new_target &Object) !&Object {
	assert function.has_constructor()
	mut combined := function.bound_arguments.clone()
	combined << arguments
	final_new_target := if voidptr(new_target) == voidptr(function.object) { function.bound_target_function } else { new_target }
	mut target := function.bound_target_function.constructor() or { panic('bound target is not a constructor') }
	return target.internal_construct(mut vm, combined, final_new_target)
}
