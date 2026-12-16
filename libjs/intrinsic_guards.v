module libjs

// Guarded intrinsic call identities (Phase 1).
//
// A guarded call may skip the prototype lookup only while every assumption it
// makes still holds: the receiver is a real array, no own property shadows the
// method, its prototype is the watched Array.prototype, and nothing mutated
// Array.prototype since the identity was captured. The epoch is bumped by the
// hooks in object.v and object_checked.v.

// Capture the identities once Array.prototype is fully populated. Called from
// initialize_collection_intrinsics after the last prototype mutation.
fn (mut vm VM) capture_array_intrinsic_guards(prototype &Object) {
	vm.array_prototype_pointer = voidptr(prototype)
	vm.array_push_key = PropertyName.from_str('push')
	vm.array_push_value = prototype.get_without_side_effects(vm.array_push_key)
	vm.array_push_epoch = vm.intrinsic_epoch
}

$if test {
	// Paired A/B measurement: off runs the ordinary lookup, on runs the guard.
	__global guarded_push_disabled bool
	pub fn set_guarded_push_for_testing(enabled bool) { guarded_push_disabled = !enabled }
}

// The guarded identity of Array.prototype.push, or none when using it would not
// be equivalent to the ordinary lookup.
fn (mut vm VM) guarded_array_push(base &Object, key PropertyName) ?Value {
	$if test {
		if guarded_push_disabled { return none }
	}
	// Cheap rejection first: almost every read is not an array inheriting
	// directly from the watched prototype.
	parent := base.prototype or { return none }
	if voidptr(parent) != vm.array_prototype_pointer { return none }
	if base.array_object == none { return none }
	if vm.intrinsic_epoch != vm.array_push_epoch { return none }
	if !key.equals(vm.array_push_key) { return none }
	if base.find_own_property(key) >= 0 { return none }
	if vm.array_push_value.is_special_empty_value() { return none }
	vm.array_push_guard_hits++
	return vm.array_push_value
}
