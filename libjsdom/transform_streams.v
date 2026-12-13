// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import libjs
import platform
import streams
import webidl

fn (mut host Host) wrap_transform_controller(native &streams.TransformStreamDefaultController) libjs.Value {
	if object := host.stream_controller_wrappers[voidptr(native)] { return libjs.Value.from_object(object) }
	mut object := libjs.Object.create(host.realm, host.transform_controller_prototype)
	object.class_name = 'TransformStreamDefaultController'
	host.transform_controllers[voidptr(object)] = native
	host.stream_controller_wrappers[voidptr(native)] = object
	return libjs.Value.from_object(object)
}

fn (host &Host) transform_controller_receiver(mut vm libjs.VM) !&streams.TransformStreamDefaultController {
	host.require_open(mut vm)!
	value := vm.this_value()
	if value.is_object() {
		if controller := host.transform_controllers[voidptr(value.as_object())] { return controller }
	}
	return vm.throw_error(.type_error, 'Expected a TransformStreamDefaultController')
}

fn (mut host Host) construct_transform_stream(mut vm libjs.VM, target &libjs.Object, prototype &libjs.Object) !&libjs.Object {
	host.require_open(mut vm)!
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	source := vm.argument(0)
	if !source.is_undefined() && !source.is_object() { return vm.throw_error(.type_error, 'TransformStream transformer must be an object') }
	writable := host.pipeline_strategy(mut vm, vm.argument(1))!
	readable := host.pipeline_strategy(mut vm, vm.argument(2))!
	parent := target.get(mut vm, libjs.PropertyName.from_str('prototype'))!
	cancel := stream_callback_member(mut vm, source, 'cancel')!
	flush := stream_callback_member(mut vm, source, 'flush')!
	readable_type := text_encoding_member(mut vm, source, 'readableType')!
	start := stream_callback_member(mut vm, source, 'start')!
	transform := stream_callback_member(mut vm, source, 'transform')!
	writable_type := text_encoding_member(mut vm, source, 'writableType')!
	transformer := streams.Transformer{
		transformer_value: host.stream_webidl_value(source)
		cancel_callback: host.pipeline_callback(cancel)
		flush_callback: host.pipeline_callback(flush)
		start_callback: host.pipeline_callback(start)
		transform_callback: host.pipeline_callback(transform)
		readable_type_value: if readable_type.is_undefined() { ?webidl.Value(none) } else { ?webidl.Value(host.stream_webidl_value(readable_type)) }
		writable_type_value: if writable_type.is_undefined() { ?webidl.Value(none) } else { ?webidl.Value(host.stream_webidl_value(writable_type)) }
	}
	native := streams.TransformStream.create_for_constructor(host.authored_stream_realm(), transformer, writable, readable) or {
		return libjs.throw_completion(host.fetch_error_value(mut vm, err))
	}
	mut object := libjs.Object.create(host.realm, if parent.is_object() { parent.as_object() } else { prototype })
	object.class_name = 'TransformStream'
	host.transform_streams[voidptr(object)] = native
	return object
}

fn (mut host Host) install_transform_streams() {
	mut prototype := libjs.Object.create(host.realm, host.realm.object_prototype)
	mut controller := libjs.Object.create(host.realm, host.realm.object_prototype)
	host.transform_controller_prototype = controller
	original := prototype
	host.define_stream_interface(mut prototype, 'TransformStream', 0, fn [host, original] (mut vm libjs.VM, target &libjs.Object) !&libjs.Object {
		mut owner := unsafe { &Host(host) }
		return owner.construct_transform_stream(mut vm, target, original)
	})
	for name in ['readable', 'writable'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			host.require_open(mut vm)!
			value := vm.this_value()
			if !value.is_object() { return vm.throw_error(.type_error, 'Expected a TransformStream') }
			stream := host.transform_streams[voidptr(value.as_object())] or { return vm.throw_error(.type_error, 'Expected a TransformStream') }
			mut owner := unsafe { &Host(host) }
			return if name == 'readable' { owner.wrap_readable_stream(stream.readable(), none) }
				else { owner.wrap_writable_stream(stream.writable(), none) }
		}, unsafe { nil })
	}
	host.define_stream_interface(mut controller, 'TransformStreamDefaultController', 0, fn (mut vm libjs.VM, _ &libjs.Object) !&libjs.Object {
		return vm.throw_error(.type_error, 'Illegal TransformStreamDefaultController constructor')
	})
	host.accessor(mut controller, 'desiredSize', fn [host] (mut vm libjs.VM) !libjs.Value {
		native := host.transform_controller_receiver(mut vm)!
		return if size := native.desired_size() { libjs.Value.from_f64(size) } else { libjs.js_null() }
	}, unsafe { nil })
	for method in ['enqueue', 'error', 'terminate'] {
		host.method_attributes(mut controller, method, 0, fn [host, method] (mut vm libjs.VM) !libjs.Value {
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut native := host.transform_controller_receiver(mut vm)!
			if method == 'terminate' { native.terminate(); return libjs.js_undefined() }
			value := streams.runtime_value(host.stream_webidl_value(vm.argument(0)))
			if method == 'enqueue' {
				native.enqueue(value) or { return libjs.throw_completion(host.fetch_error_value(mut vm, err)) }
			} else {
				streams.transform_stream_default_controller_error(mut native, value)
			}
			return libjs.js_undefined()
		}, stream_method_attributes)
	}
}
