module libjs

import os

// Translated from LibJS/Runtime/DeclarativeEnvironment.{h,cpp}. The upstream
// environment-shape cache and parallel binding vectors are folded into one
// binding list; deleted bindings keep their slot so indices stay stable.

pub struct DeclarativeBinding {
pub mut:
	name           Utf16String
	value          Value
	strict         bool
	mutable_       bool
	can_be_deleted bool
	initialized    bool
	deleted        bool
}

@[heap]
pub struct DeclarativeEnvironment {
	EnvironmentBase
pub mut:
	bindings          []DeclarativeBinding
	catch_environment bool
	serial_number     u64
	// ClassDefinitionEvaluation restores its private environment together with
	// this lexical scope, including catch unwinding after a computed key throws.
	restores_private_environment bool
	outer_private_environment ?&PrivateEnvironment
mut:
	binding_lookup_hints ?&BindingLookupHints
}

pub fn DeclarativeEnvironment.create(outer ?Environment) &DeclarativeEnvironment {
	return &DeclarativeEnvironment{
		kind:        .declarative
		outer:       outer
		declarative: true
	}
}

fn (environment &DeclarativeEnvironment) find_binding_index(name Utf16String) int {
	$if test {
		if binding_lookup_hints_disabled { return environment.find_binding_index_linear(name) }
	}
	if environment.bindings.len >= binding_lookup_hint_minimum {
		return environment.find_binding_index_with_hints(name)
	}
	return environment.find_binding_index_linear(name)
}

$if test {
	__global binding_scan_prefilter_disabled bool
	pub fn set_binding_scan_prefilter_for_testing(enabled bool) { binding_scan_prefilter_disabled = !enabled }
}

const leaf_single_unit_binding_scan = os.getenv('VOX_LIBJS_LEAF_SINGLE_UNIT_BINDING_SCAN') != '0'
const leaf_two_unit_binding_scan = os.getenv('VOX_LIBJS_LEAF_TWO_UNIT_BINDING_SCAN') != '0'

// Keep the one-unit scan in a leaf function. It compares the whole name
// without saving the registers used by the general scan's memcmp call.
@[noinline]
fn (environment &DeclarativeEnvironment) find_single_unit_binding_index(unit u16) int {
	bindings := unsafe { &DeclarativeBinding(environment.bindings.data) }
	for index in 0 .. environment.bindings.len {
		binding := unsafe { &bindings[index] }
		if !binding.deleted && binding.name.count == 1 && unsafe { binding.name.units[0] } == unit {
			return index
		}
	}
	return -1
}

// Both names cover exactly four bytes. A fixed-size comparison also
// works for an unaligned view into mapped bytecode.
@[noinline]
fn (environment &DeclarativeEnvironment) find_two_unit_binding_index(word u32) int {
	bindings := unsafe { &DeclarativeBinding(environment.bindings.data) }
	for index in 0 .. environment.bindings.len {
		binding := unsafe { &bindings[index] }
		if !binding.deleted && binding.name.count == 2 {
			mut candidate := u32(0)
			unsafe { C.memcpy(&candidate, binding.name.units, sizeof(candidate)) }
			if candidate == word { return index }
		}
	}
	return -1
}

@[inline]
fn (environment &DeclarativeEnvironment) find_binding_index_linear(name Utf16String) int {
	if name.count == 1 && leaf_single_unit_binding_scan {
		return environment.find_single_unit_binding_index(unsafe { name.units[0] })
	}
	if name.count == 2 && leaf_two_unit_binding_scan {
		mut word := u32(0)
		unsafe { C.memcpy(&word, name.units, sizeof(word)) }
		return environment.find_two_unit_binding_index(word)
	}
	return environment.find_binding_index_linear_general(name)
}

@[noinline]
@[direct_array_access]
fn (environment &DeclarativeEnvironment) find_binding_index_linear_general(name Utf16String) int {
	length := name.count
	units := name.units
	if length == 1 {
		// A single UTF-16 unit identifies the whole name, including lone
		// surrogate units. Check the live slot before reading its unit.
		unit := unsafe { units[0] }
		for index in 0 .. environment.bindings.len {
			binding := &environment.bindings[index]
			if !binding.deleted && binding.name.count == 1 && unsafe { binding.name.units[0] } == unit {
				return index
			}
		}
		return -1
	}
	// The loop uses the current array length and compares names without mutating it.
	$if test {
		if binding_scan_prefilter_disabled {
			for index in 0 .. environment.bindings.len {
				binding := &environment.bindings[index]
				if !binding.deleted && binding.name == name { return index }
			}
			return -1
		}
	}
	// Most bindings differ in length or in their first or last unit; reject them
	// without a call. Equal candidates compare all code units, as == does.
	if length == 0 {
		for index in 0 .. environment.bindings.len {
			binding := &environment.bindings[index]
			if !binding.deleted && binding.name.count == 0 { return index }
		}
		return -1
	}
	first := unsafe { units[0] }
	last := unsafe { units[length - 1] }
	for index in 0 .. environment.bindings.len {
		binding := &environment.bindings[index]
		if binding.deleted || binding.name.count != length {
			continue
		}
		candidate := binding.name.units
		if voidptr(candidate) == voidptr(units) {
			return index
		}
		if unsafe {
			candidate[0] == first && candidate[length - 1] == last
				&& vmemcmp(candidate, units, length * int(sizeof(u16))) == 0
		} {
			return index
		}
	}
	return -1
}

pub fn (environment &DeclarativeEnvironment) is_catch_environment() bool {
	return environment.catch_environment
}

pub fn (mut environment DeclarativeEnvironment) set_is_catch_environment(value bool) {
	environment.catch_environment = value
}

pub fn (environment &DeclarativeEnvironment) environment_serial_number() u64 {
	return environment.serial_number
}

pub fn (environment &DeclarativeEnvironment) binding_count() int {
	return environment.bindings.count(!it.deleted)
}

// This is not a method defined in the spec; upstream keeps it for debugging.
pub fn (environment &DeclarativeEnvironment) binding_names() []Utf16String {
	mut names := []Utf16String{}
	for binding in environment.bindings {
		if !binding.deleted {
			names << binding.name
		}
	}
	return names
}

pub fn (environment &DeclarativeEnvironment) has_binding_named(name Utf16String) bool {
	return environment.find_binding_index(name) >= 0
}

pub fn (environment &DeclarativeEnvironment) binding_is_mutable_by_name(name Utf16String) bool {
	index := environment.find_binding_index(name)
	if index < 0 {
		panic('binding_is_mutable_by_name: no binding named ${name.str()}')
	}
	return environment.bindings[index].mutable_
}

// 9.1.1.1.1 HasBinding ( N ), https://tc39.es/ecma262/#sec-declarative-environment-records-hasbinding-n
pub fn (environment &DeclarativeEnvironment) has_binding(mut vm VM, name Utf16String) !(bool, ?int) {
	index := environment.find_binding_index(name)
	if index < 0 {
		return false, none
	}
	if environment.is_permanently_screwed_by_eval() {
		return true, none
	}
	return true, index
}

// 9.1.1.1.2 CreateMutableBinding ( N, D ), https://tc39.es/ecma262/#sec-declarative-environment-records-createmutablebinding-n-d
pub fn (mut environment DeclarativeEnvironment) create_mutable_binding(mut vm VM, name Utf16String, can_be_deleted bool) ! {
	// 1. Assert: envRec does not already have a binding for N.
	// NOTE: Upstream skips this to avoid an O(n) traversal.
	// 2. Create a mutable binding in envRec for N and record that it is uninitialized.
	environment.bindings << DeclarativeBinding{
		name:           name
		mutable_:       true
		can_be_deleted: can_be_deleted
	}
	environment.serial_number++
	// 3. Return unused.
}

// The caller has established that the name is absent and that the value
// can initialize a binding. The intermediate uninitialized slot is private.
@[inline]
fn (mut environment DeclarativeEnvironment) append_initialized_mutable_binding(name Utf16String, value Value) {
	push_within_capacity(mut environment.bindings, DeclarativeBinding{
		name: name
		value: value
		mutable_: true
		initialized: true
	})
	environment.serial_number++
}

// 9.1.1.1.3 CreateImmutableBinding ( N, S ), https://tc39.es/ecma262/#sec-declarative-environment-records-createimmutablebinding-n-s
pub fn (mut environment DeclarativeEnvironment) create_immutable_binding(mut vm VM, name Utf16String, strict bool) ! {
	// 2. Create an immutable binding in envRec for N and record that it is uninitialized.
	//    If S is true, record that the newly created binding is a strict binding.
	environment.bindings << DeclarativeBinding{
		name:   name
		strict: strict
	}
	environment.serial_number++
	// 3. Return unused.
}

// 9.1.1.1.4 InitializeBinding ( N, V ), https://tc39.es/ecma262/#sec-declarative-environment-records-initializebinding-n-v
pub fn (mut environment DeclarativeEnvironment) initialize_binding(mut vm VM, name Utf16String, value Value, hint InitializeBindingHint) ! {
	index := environment.find_binding_index(name)
	if index < 0 {
		panic('InitializeBinding: no binding named ${name.str()}')
	}
	return environment.initialize_binding_direct(mut vm, index, value, hint)
}

@[inline]
fn (environment &DeclarativeEnvironment) binding_slot(index int) &DeclarativeBinding {
	if u64(index) >= u64(environment.bindings.len) {
		panic('Declarative binding index is outside the environment')
	}
	return unsafe { &DeclarativeBinding(environment.bindings.data) + index }
}

@[noinline]
fn binding_not_initialized_error(mut vm VM, name Utf16String) IError {
	return vm.throw_error_type(.reference_error, .binding_not_initialized, name.str())
}

@[noinline]
fn binding_immutable_error(mut vm VM) IError {
	return vm.throw_error_type(.type_error, .invalid_assign_to_const)
}

pub fn (mut environment DeclarativeEnvironment) initialize_binding_direct(mut vm VM, index int, value Value, hint InitializeBindingHint) ! {
	// 1. Assert: envRec must have an uninitialized binding for N.
	mut binding := environment.binding_slot(index)
	if binding.initialized {
		panic('InitializeBinding: binding ${binding.name.str()} is already initialized')
	}
	if value.is_special_empty_value() {
		panic('InitializeBinding: the special empty value cannot initialize a binding')
	}
	// 2. If hint is not normal, perform ? AddDisposableResource(envRec.[[DisposeCapability]], V, hint).
	if hint != .normal {
		return vm.throw_error(.internal_error, 'Disposable bindings require the explicit resource management translation')
	}
	// 3. Set the bound value for N in envRec to V.
	binding.value = value
	binding.initialized = true
	// 5. Return unused.
}

// 9.1.1.1.5 SetMutableBinding ( N, V, S ), https://tc39.es/ecma262/#sec-declarative-environment-records-setmutablebinding-n-v-s
pub fn (mut environment DeclarativeEnvironment) set_mutable_binding(mut vm VM, name Utf16String, value Value, strict bool) ! {
	// 1. If envRec does not have a binding for N, then
	index := environment.find_binding_index(name)
	if index < 0 {
		// a. If S is true, throw a ReferenceError exception.
		if strict {
			return vm.throw_error_type(.reference_error, .unknown_identifier, name.str())
		}
		// b. Perform ! envRec.CreateMutableBinding(N, true).
		environment.create_mutable_binding(mut vm, name, true)!
		// c. Perform ! envRec.InitializeBinding(N, V, normal).
		environment.initialize_binding(mut vm, name, value, .normal)!
		// d. Return unused.
		return
	}
	// 2-5. (extracted into a non-standard function below)
	environment.set_mutable_binding_direct(mut vm, index, value, strict)!
	// 6. Return unused.
}

pub fn (mut environment DeclarativeEnvironment) set_mutable_binding_direct(mut vm VM, index int, value Value, strict_argument bool) ! {
	mut binding := environment.binding_slot(index)
	// 3. If the binding for N in envRec has not yet been initialized, throw a ReferenceError exception.
	if !binding.initialized {
		return binding_not_initialized_error(mut vm, binding.name)
	}
	// 4. Else if the binding for N in envRec is a mutable binding, change its bound value to V.
	if binding.mutable_ {
		binding.value = value
	} else if strict_argument || binding.strict {
		// 2, 5. The binding's strictness also makes this assignment throw.
		return binding_immutable_error(mut vm)
	}
}

// 9.1.1.1.6 GetBindingValue ( N, S ), https://tc39.es/ecma262/#sec-declarative-environment-records-getbindingvalue-n-s
pub fn (mut environment DeclarativeEnvironment) get_binding_value(mut vm VM, name Utf16String, strict bool) !Value {
	// 1. Assert: envRec has a binding for N.
	index := environment.find_binding_index(name)
	if index < 0 {
		panic('GetBindingValue: no binding named ${name.str()}')
	}
	// 2-3. (extracted into a non-standard function below)
	return environment.get_binding_value_direct(mut vm, index)
}

pub fn (environment &DeclarativeEnvironment) get_binding_value_direct(mut vm VM, index int) !Value {
	binding := environment.binding_slot(index)
	// 2. If the binding for N in envRec is an uninitialized binding, throw a ReferenceError exception.
	if !binding.initialized {
		return binding_not_initialized_error(mut vm, binding.name)
	}
	// 3. Return the value currently bound to N in envRec.
	return binding.value
}

// 9.1.1.1.7 DeleteBinding ( N ), https://tc39.es/ecma262/#sec-declarative-environment-records-deletebinding-n
pub fn (mut environment DeclarativeEnvironment) delete_binding(mut vm VM, name Utf16String) !bool {
	// 1. Assert: envRec has a binding for the name that is the value of N.
	index := environment.find_binding_index(name)
	if index < 0 {
		panic('DeleteBinding: no binding named ${name.str()}')
	}
	// 2. If the binding for N in envRec cannot be deleted, return false.
	if !environment.bindings[index].can_be_deleted {
		return false
	}
	// 3. Remove the binding for N from envRec.
	// NOTE: The slot stays in place so indices of later bindings do not move.
	environment.bindings[index].deleted = true
	environment.bindings[index].name = Utf16String.new()
	environment.serial_number++
	// 4. Return true.
	return true
}

pub fn (mut environment DeclarativeEnvironment) initialize_or_set_mutable_binding(mut vm VM, name Utf16String, value Value) ! {
	index := environment.find_binding_index(name)
	if index < 0 {
		panic('initialize_or_set_mutable_binding: no binding named ${name.str()}')
	}
	if !environment.bindings[index].initialized {
		environment.initialize_binding_direct(mut vm, index, value, .normal)!
	} else {
		environment.set_mutable_binding_direct(mut vm, index, value, false)!
	}
}
