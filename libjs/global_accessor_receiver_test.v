module libjs

fn accessor_receiver_eval(mut vm VM, source string) !Value {
	mut script := Script.parse(source, vm.realm(), 'global-accessor.js', unsafe { nil })!
	return vm.run_with_limits(mut script, ExecutionLimits{max_instructions: 100000})
}

fn test_script_global_accessors_use_global_this_instead_of_the_hidden_global() {
	mut vm := VM.create()
	initialize_host_defined_realm(mut vm, RealmGlobalHooks{
		create_global_this_value: fn (realm &Realm) &Object { return Object.create(realm, none) }
	})!
	mut global := vm.global_object()
	global_this := vm.realm().global_environment_record().global_this_value
	getter := accessor_receiver_eval(mut vm, '(function(){"use strict";return this})')!
	global.define_property_or_throw(mut vm, PropertyName.from_str('scriptAccessor'), PropertyDescriptor{getter: getter, configurable: true})!
	result := accessor_receiver_eval(mut vm, 'scriptAccessor')!
	assert voidptr(result.as_object()) == voidptr(global_this)
	// A built-in supplied as a getter through the script descriptor path is
	// equally script-defined; native-ness alone must not expose the Window.
	builtin := accessor_receiver_eval(mut vm, 'Object.prototype.valueOf')!
	global.define_property_or_throw(mut vm, PropertyName.from_str('builtinAccessor'), PropertyDescriptor{getter: builtin, configurable: true})!
	assert voidptr(accessor_receiver_eval(mut vm, 'builtinAccessor')!.as_object()) == voidptr(global_this)
	setter := accessor_receiver_eval(mut vm, '(function(v){"use strict";observed=this;assigned=v})')!
	global.define_property_or_throw(mut vm, PropertyName.from_str('scriptSetter'), PropertyDescriptor{setter: setter, configurable: true})!
	accessor_receiver_eval(mut vm, 'var observed,assigned;scriptSetter=42')!
	assert voidptr(global.get(mut vm, PropertyName.from_str('observed'))!.as_object()) == voidptr(global_this)
	assert global.get(mut vm, PropertyName.from_str('assigned'))!.as_double() == 42
	other := Object.create(vm.realm(), none)
	assert voidptr(global.internal_get(mut vm, PropertyName.from_str('scriptAccessor'), Value.from_object(other))!.as_object()) == voidptr(other)
}

fn test_host_global_accessors_retain_their_global_receiver() {
	mut vm := VM.create()
	initialize_host_defined_realm(mut vm, RealmGlobalHooks{
		create_global_object: fn (realm &Realm) &Object { return Object.create(realm, none) }
		create_global_this_value: fn (realm &Realm) &Object { return Object.create(realm, none) }
	})!
	mut global := vm.global_object()
	global.define_native_accessor(mut vm, vm.realm(), PropertyName.from_str('hostAccessor'), fn (mut vm VM) !Value {
		return vm.this_value()
	}, unsafe { nil }, attribute_configurable, none)
	assert voidptr(accessor_receiver_eval(mut vm, 'hostAccessor')!.as_object()) == voidptr(global)
}
