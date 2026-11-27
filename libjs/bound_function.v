module libjs

// Runtime/BoundFunction.{h,cpp}: BoundFunctionCreate, [[Call]] and [[Construct]]. The native
// target owns callee-frame allocation in this port; forwarding therefore builds
// the concatenated argument list rather than shifting a shared frame in place.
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
	mut combined := function.bound_arguments.clone()
	combined << arguments
	mut target := Value.from_object(function.bound_target_function).as_function()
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
