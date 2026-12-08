module libjs

// Runtime/Object.cpp::define_{native,direct,cached}_accessor and engine-private
// property storage. Ordinary objects store accessor cells at shape offsets. Intrinsic function
// prototypes are supplied by the embedding until the Intrinsics graph exists.
pub fn (mut object Object) define_native_accessor(mut vm VM, realm &Realm, key PropertyName, getter NativeFunctionPointer, setter NativeFunctionPointer, attributes u8, function_prototype ?&Object) {
	mut getter_function := ?&Object(none)
	mut setter_function := ?&Object(none)
	if getter != unsafe { nil } {
		function := NativeFunction.create(mut vm, realm, function_prototype, getter, 0, key, 'get')
		getter_function = function.object
	}
	if setter != unsafe { nil } {
		function := NativeFunction.create(mut vm, realm, function_prototype, setter, 1, key, 'set')
		setter_function = function.object
	}
	object.define_direct_accessor(key, getter_function, setter_function, attributes)
}

pub fn (mut object Object) define_direct_accessor(key PropertyName, getter ?&Object, setter ?&Object, attributes u8) {
	if object.is_global_object { mark_host_global_accessor_functions(getter, setter) }
	index := object.find_own_property(key)
	if index >= 0 && object.stored_own_value(index).is_accessor() {
		mut accessor := object.stored_own_value(index).as_accessor()
		// This host helper augments an existing accessor. Absent callbacks leave
		// it unchanged; JavaScript descriptor updates use DefineOwnProperty.
		if function := getter { accessor.set_getter(function) }
		if function := setter { accessor.set_setter(function) }
		return
	}
	object.define_direct_property(key, Value.from_accessor(Accessor.create(getter, setter, none)),
		attributes)
}

pub fn (object &Object) get_engine_private_property(key &Symbol) ?OwnProperty {
	assert key.is_private()
	index := object.find_own_property(PropertyName.from_symbol(key))
	if index < 0 { return none }
	return object.own_property_at(index)
}

pub fn (mut object Object) set_engine_private_property(key &Symbol, value Value) {
	assert key.is_private()
	object.define_direct_property(PropertyName.from_symbol(key), value, 0)
}

pub fn (mut object Object) delete_engine_private_property(key &Symbol) {
	assert key.is_private()
	index := object.find_own_property(PropertyName.from_symbol(key))
	if index >= 0 {
		object.delete_own_property_at(index)
	}
}

pub fn (mut object Object) define_direct_cached_accessor(key PropertyName, getter ?&Object, setter ?&Object, attributes u8) {
	object.clear_cached_accessor_value(key)
	object.define_direct_accessor(key, getter, setter, attributes)
	index := object.find_own_property(key)
	assert index >= 0 && object.stored_own_value(index).is_accessor()
	mut accessor := object.stored_own_value(index).as_accessor()
	if accessor.cached_value_key == none {
		accessor.set_cached_value_key(Symbol.create_private())
	}
}

pub fn (mut object Object) clear_cached_accessor_value(key PropertyName) {
	index := object.find_own_property(key)
	if index < 0 || !object.stored_own_value(index).is_accessor() { return }
	accessor := object.stored_own_value(index).as_accessor()
	if cached_key := accessor.cached_value_key {
		object.delete_engine_private_property(cached_key)
	}
}

// Script accessors (including built-ins installed by script) see the global
// this value. Only accessors installed by the host retain the global object.
fn accessor_this_value(function Value, receiver Value) Value {
	if !receiver.is_object() || !function.is_object() { return receiver }
	if function.as_object().function_slots.global_object_accessor { return receiver }
	if global_this := receiver.as_object().slots.global_this_value {
		return Value.from_object(global_this)
	}
	return receiver
}

fn mark_host_global_accessor_functions(getter ?&Object, setter ?&Object) {
	for function in [getter, setter] {
		if selected := function {
			mut object := unsafe { &Object(selected) }
			object.mut_function_slots().global_object_accessor = true
		}
	}
}

fn (mut object Object) set_global_this_value(this_value &Object) {
	object.is_global_object = true
	if voidptr(&object) != voidptr(this_value) { object.mut_slots().global_this_value = this_value }
	// The host may define accessors while creating its global, before the
	// global environment is attached. Brand those initial host functions too.
	for key in object.own_property_keys() {
		if descriptor := object.internal_get_own_property(key) {
			getter := descriptor.getter or { js_undefined() }
			setter := descriptor.setter or { js_undefined() }
			mark_host_global_accessor_functions(
				if getter.is_object() { ?&Object(getter.as_object()) } else { none },
				if setter.is_object() { ?&Object(setter.as_object()) } else { none })
		}
	}
}
