// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import libjs
import platform
import streams
import webidl

fn (mut host Host) wrap_writable_stream(native &streams.WritableStream, parent ?&libjs.Object) libjs.Value {
	if object := host.writable_stream_wrappers[voidptr(native)] { return libjs.Value.from_object(object) }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut object := libjs.Object.create(host.realm, parent or { host.writable_stream_prototype })
	object.class_name = 'WritableStream'
	host.writable_streams[voidptr(object)] = native
	host.writable_stream_wrappers[voidptr(native)] = object
	return libjs.Value.from_object(object)
}

fn (mut host Host) wrap_writable_controller(native &streams.WritableStreamDefaultController) libjs.Value {
	if object := host.stream_controller_wrappers[voidptr(native)] { return libjs.Value.from_object(object) }
	mut object := libjs.Object.create(host.realm, host.writable_controller_prototype)
	object.class_name = 'WritableStreamDefaultController'
	host.writable_controllers[voidptr(object)] = native
	host.stream_controller_wrappers[voidptr(native)] = object
	return libjs.Value.from_object(object)
}

fn (host &Host) writable_stream_receiver(mut vm libjs.VM, value libjs.Value) !&streams.WritableStream {
	host.require_open(mut vm)!
	if value.is_object() {
		if stream := host.writable_streams[voidptr(value.as_object())] { return stream }
	}
	return vm.throw_error(.type_error, 'Expected a WritableStream')
}

fn (host &Host) writable_controller_receiver(mut vm libjs.VM) !&streams.WritableStreamDefaultController {
	host.require_open(mut vm)!
	value := vm.this_value()
	if value.is_object() {
		if controller := host.writable_controllers[voidptr(value.as_object())] { return controller }
	}
	return vm.throw_error(.type_error, 'Expected a WritableStreamDefaultController')
}

fn (mut host Host) construct_writable_stream(mut vm libjs.VM, target &libjs.Object) !&libjs.Object {
	host.require_open(mut vm)!
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	source := vm.argument(0)
	if !source.is_undefined() && !source.is_object() { return vm.throw_error(.type_error, 'WritableStream sink must be an object') }
	strategy := host.pipeline_strategy(mut vm, vm.argument(1))!
	parent := target.get(mut vm, libjs.PropertyName.from_str('prototype'))!
	abort := stream_callback_member(mut vm, source, 'abort')!
	close := stream_callback_member(mut vm, source, 'close')!
	start := stream_callback_member(mut vm, source, 'start')!
	type_value := text_encoding_member(mut vm, source, 'type')!
	write := stream_callback_member(mut vm, source, 'write')!
	sink := streams.UnderlyingSink{
		underlying_sink_value: host.stream_webidl_value(source)
		abort_callback: host.pipeline_callback(abort)
		close_callback: host.pipeline_callback(close)
		start_callback: host.pipeline_callback(start)
		write_callback: host.pipeline_callback(write)
		type_value: if type_value.is_undefined() { ?webidl.Value(none) } else { ?webidl.Value(host.stream_webidl_value(type_value)) }
	}
	native := streams.WritableStream.create_for_constructor(host.authored_stream_realm(), sink, strategy) or {
		return libjs.throw_completion(host.fetch_error_value(mut vm, err))
	}
	return host.wrap_writable_stream(native, if parent.is_object() { ?&libjs.Object(parent.as_object()) } else { none }).as_object()
}

fn (mut host Host) install_writable_streams() {
	mut prototype := libjs.Object.create(host.realm, host.realm.object_prototype)
	mut controller := libjs.Object.create(host.realm, host.realm.object_prototype)
	host.writable_stream_prototype, host.writable_controller_prototype = prototype, controller
	host.install_stream_writer()
	host.define_stream_interface(mut prototype, 'WritableStream', 0, fn [host] (mut vm libjs.VM, target &libjs.Object) !&libjs.Object {
		mut owner := unsafe { &Host(host) }
		return owner.construct_writable_stream(mut vm, target)
	})
	host.accessor(mut prototype, 'locked', fn [host] (mut vm libjs.VM) !libjs.Value {
		return libjs.Value.from_bool(host.writable_stream_receiver(mut vm, vm.this_value())!.locked())
	}, unsafe { nil })
	for method in ['abort', 'close'] {
		host.method_attributes(mut prototype, method, 0, fn [host, method] (mut vm libjs.VM) !libjs.Value {
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			mut stream := host.writable_stream_receiver(mut vm, vm.this_value()) or { return owner.reject_stream_operation(mut vm, err) }
			promise := if method == 'close' { stream.close() }
				else { stream.abort(streams.runtime_value(host.stream_webidl_value(vm.argument(0)))) }
			return owner.wrap_stream_promise(mut vm, promise.as_webidl_promise())
		}, stream_method_attributes)
	}
	host.method_attributes(mut prototype, 'getWriter', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		mut native := host.writable_stream_receiver(mut vm, vm.this_value())!
		return owner.new_stream_writer(mut vm, mut native, none)
	}, stream_method_attributes)
	host.define_stream_interface(mut controller, 'WritableStreamDefaultController', 0, fn (mut vm libjs.VM, _ &libjs.Object) !&libjs.Object {
		return vm.throw_error(.type_error, 'Illegal WritableStreamDefaultController constructor')
	})
	host.accessor(mut controller, 'signal', fn [host] (mut vm libjs.VM) !libjs.Value {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		native := host.writable_controller_receiver(mut vm)!
		return owner.wrap_abort_signal(native.signal().dom_signal())
	}, unsafe { nil })
	host.method_attributes(mut controller, 'error', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut native := host.writable_controller_receiver(mut vm)!
		streams.writable_stream_default_controller_error_if_needed(mut native, streams.runtime_value(host.stream_webidl_value(vm.argument(0))))
		return libjs.js_undefined()
	}, stream_method_attributes)
}

fn (mut host Host) close_writable_streams(reason webidl.Value) {
	for _, mut stream in host.transform_streams { stream.error_value(reason) }
	for _, stream in host.writable_streams {
		mut controller := stream.controller()
		streams.writable_stream_default_controller_error_if_needed(mut controller, streams.runtime_value(reason))
	}
	for _, mut writer in host.writable_writers { writer.release_lock() }
	host.transform_streams.clear()
	host.transform_controllers.clear()
	host.writable_streams.clear()
	host.writable_stream_wrappers.clear()
	host.writable_writers.clear()
	host.writable_controllers.clear()
}
