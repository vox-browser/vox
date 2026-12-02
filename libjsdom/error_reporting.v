// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import libjs
import platform

fn (mut host Host) install_error_reporting() ! {
	mut prototype := libjs.Object.create(host.realm, host.event_prototype)
	host.error_event_prototype = prototype
	host.register_event_interface(mut prototype, 'ErrorEvent', 'Event', fn [host] (mut vm libjs.VM, new_target &libjs.Object) !&libjs.Object {
		host.require_open(mut vm)!
		if vm.argument_count() == 0 {
			return vm.throw_error(.type_error, 'ErrorEvent requires a type')
		}
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		type_ := vm.argument(0).to_primitive_string(mut vm)!.str()
		options := vm.argument(1)
		if !options.is_nullish() && !options.is_object() {
			return vm.throw_error(.type_error, 'ErrorEventInit must be a dictionary')
		}
		bubbles := text_encoding_member(mut vm, options, 'bubbles')!.to_boolean()
		cancelable := text_encoding_member(mut vm, options, 'cancelable')!.to_boolean()
		composed := text_encoding_member(mut vm, options, 'composed')!.to_boolean()
		colno := text_encoding_member(mut vm, options, 'colno')!.to_u32(mut vm)!
		value := text_encoding_member(mut vm, options, 'error')!
		filename_value := text_encoding_member(mut vm, options, 'filename')!
		filename := if filename_value.is_undefined() { '' } else { query_usv(mut vm, filename_value)! }
		lineno := text_encoding_member(mut vm, options, 'lineno')!.to_u32(mut vm)!
		message_value := text_encoding_member(mut vm, options, 'message')!
		message := if message_value.is_undefined() { '' } else { message_value.to_primitive_string(mut vm)!.str() }
		parent := new_target.get(mut vm, libjs.PropertyName.from_str('prototype'))!
		mut owner := unsafe { &Host(host) }
		native := dom.ErrorEvent.construct_impl(type_, dom.ErrorEventInit{
			EventInit: dom.EventInit{bubbles: bubbles, cancelable: cancelable, composed: composed}
			message: message
			filename: filename
			lineno: lineno
			colno: colno
			error: owner.native_abort_reason(value)
		})!
		mut object := libjs.Object.create(host.realm, if parent.is_object() {
			parent.as_object()
		} else {
			host.error_event_prototype
		})
		return owner.register_event_wrapper(mut object, unsafe { &dom.Event(native) }).as_object()
	})!
	for name in ['message', 'filename', 'lineno', 'colno', 'error'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			event := host.event(mut vm)!
			if event.interface_ != .error_event {
				return vm.throw_error(.type_error, 'Expected ErrorEvent')
			}
			native := unsafe { &dom.ErrorEvent(event) }
			return match name {
				'message' { libjs.Value.from_string(vm.create_string_from_str(native.message())) }
				'filename' { libjs.Value.from_string(vm.create_string_from_str(native.filename())) }
				'lineno' { libjs.Value.from_f64(f64(native.lineno())) }
				'colno' { libjs.Value.from_f64(f64(native.colno())) }
				else {
					mut owner := unsafe { &Host(host) }
					owner.abort_reason_value(mut vm, native.error().as_webidl_value()!)!
				}
			}
		}, unsafe { nil })
	}
	mut global := host.realm.global_object_record()
	host.method_attributes(mut global, 'reportError', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		host.window_receiver(mut vm)!
		if vm.argument_count() == 0 {
			return vm.throw_error(.type_error, 'reportError requires an argument')
		}
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		mut window := owner.frame_window(mut vm)!
		mut scope := window.window_or_worker_global_scope()
		scope.report_error(owner.native_abort_reason(vm.argument(0)))
		return libjs.js_undefined()
	}, libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable)
}
