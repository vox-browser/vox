// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import libjs
import platform

fn (mut host Host) install_toggle_events() ! {
	mut vm := host.vm
	mut prototype := libjs.Object.create(host.realm, host.event_prototype)
	host.toggle_event_prototype = prototype
	construct := fn [host] (mut vm libjs.VM, new_target &libjs.Object) !&libjs.Object {
		host.require_open(mut vm)!
		if vm.argument_count() == 0 { return vm.throw_error(.type_error, 'ToggleEvent requires a type') }
		persistent := platform.enter_persistent(); defer { platform.leave_persistent(persistent) }
		type_ := vm.argument(0).to_primitive_string(mut vm)!.str()
		options := vm.argument(1)
		if !options.is_nullish() && !options.is_object() { return vm.throw_error(.type_error, 'ToggleEventInit must be an object') }
		bubbles := text_encoding_member(mut vm, options, 'bubbles')!.to_boolean()
		cancelable := text_encoding_member(mut vm, options, 'cancelable')!.to_boolean()
		composed := text_encoding_member(mut vm, options, 'composed')!.to_boolean()
		new_value := text_encoding_member(mut vm, options, 'newState')!
		new_state := if new_value.is_undefined() { '' } else { new_value.to_primitive_string(mut vm)!.str() }
		old_value := text_encoding_member(mut vm, options, 'oldState')!
		old_state := if old_value.is_undefined() { '' } else { old_value.to_primitive_string(mut vm)!.str() }
		source_value := text_encoding_member(mut vm, options, 'source')!
		source := if source_value.is_nullish() { ?&dom.Element(none) } else {
			?&dom.Element(host.popover_element_argument(mut vm, source_value)!)
		}
		parent := new_target.get(mut vm, libjs.PropertyName.from_str('prototype'))!
		mut native := dom.ToggleEvent.construct_impl(type_, dom.ToggleEventInit{bubbles: bubbles, cancelable: cancelable, composed: composed, old_state: old_state, new_state: new_state, source: source})!
		native.set_is_trusted(false)
		mut owner := unsafe { &Host(host) }
		mut object := libjs.Object.create(host.realm, if parent.is_object() { parent.as_object() } else { host.toggle_event_prototype })
		return owner.register_event_wrapper(mut object, unsafe { &dom.Event(native) }).as_object()
	}
	host.closures << voidptr(construct)
	mut global := host.realm.global_object_record()
	event_constructor := global.get(mut vm, libjs.PropertyName.from_str('Event'))!
	mut constructor := libjs.NativeFunction.create_constructor(mut vm, host.realm, event_constructor.as_object(),
		fn (mut vm libjs.VM) !libjs.Value { return vm.throw_error(.type_error, 'ToggleEvent requires new') }, construct, 1, libjs.PropertyName.from_str('ToggleEvent')).object
	constructor.define_direct_property(libjs.PropertyName.from_str('prototype'), libjs.Value.from_object(prototype), 0)
	prototype.define_direct_property(libjs.PropertyName.from_str('constructor'), libjs.Value.from_object(constructor), libjs.attribute_writable | libjs.attribute_configurable)
	prototype.define_direct_property(libjs.PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()), libjs.Value.from_string(vm.create_string_from_str('ToggleEvent')), libjs.attribute_configurable)
	global.define_direct_property(libjs.PropertyName.from_str('ToggleEvent'), libjs.Value.from_object(constructor), libjs.attribute_writable | libjs.attribute_configurable)
	for name in ['oldState', 'newState', 'source'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			event := host.event(mut vm)!
			if event.interface_ != .toggle_event { return vm.throw_error(.type_error, 'Expected a ToggleEvent') }
			toggle := unsafe { &dom.ToggleEvent(event) }
			if name == 'source' {
				mut owner := unsafe { &Host(host) }
				return if source := toggle.source() { owner.wrap_node(source.as_node()) } else { libjs.js_null() }
			}
			return libjs.Value.from_string(vm.create_string_from_str(if name == 'oldState' {
				toggle.old_state()
			} else { toggle.new_state() }))
		}, unsafe { nil })
	}
}
