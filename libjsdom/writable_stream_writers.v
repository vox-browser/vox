// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import libjs
import platform
import streams

fn (mut host Host) new_stream_writer(mut vm libjs.VM, mut stream streams.WritableStream, parent ?&libjs.Object) !libjs.Value {
	writer := stream.get_writer() or { return libjs.throw_completion(host.fetch_error_value(mut vm, err)) }
	mut object := libjs.Object.create(host.realm, parent or { host.writable_writer_prototype })
	object.class_name = 'WritableStreamDefaultWriter'
	host.writable_writers[voidptr(object)] = writer
	return libjs.Value.from_object(object)
}

fn (host &Host) stream_writer_receiver(mut vm libjs.VM) !&streams.WritableStreamDefaultWriter {
	host.require_open(mut vm)!
	value := vm.this_value()
	if value.is_object() {
		if writer := host.writable_writers[voidptr(value.as_object())] { return writer }
	}
	return vm.throw_error(.type_error, 'Expected a WritableStreamDefaultWriter')
}

fn (mut host Host) install_stream_writer() {
	mut prototype := libjs.Object.create(host.realm, host.realm.object_prototype)
	host.writable_writer_prototype = prototype
	host.define_stream_interface(mut prototype, 'WritableStreamDefaultWriter', 1, fn [host] (mut vm libjs.VM, target &libjs.Object) !&libjs.Object {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		mut stream := host.writable_stream_receiver(mut vm, vm.argument(0))!
		parent := target.get(mut vm, libjs.PropertyName.from_str('prototype'))!
		return owner.new_stream_writer(mut vm, mut stream, if parent.is_object() { ?&libjs.Object(parent.as_object()) } else { none })!.as_object()
	})
	for name in ['closed', 'ready'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			writer := host.stream_writer_receiver(mut vm) or { return owner.reject_stream_operation(mut vm, err) }
			promise := if name == 'closed' { writer.closed() } else { writer.ready() }
			return owner.wrap_stream_promise(mut vm, promise.as_webidl_promise())
		}, unsafe { nil })
	}
	host.accessor(mut prototype, 'desiredSize', fn [host] (mut vm libjs.VM) !libjs.Value {
		writer := host.stream_writer_receiver(mut vm)!
		size := writer.desired_size_for_bindings() or { return libjs.throw_completion(host.fetch_error_value(mut vm, err)) }
		return if value := size.value { libjs.Value.from_f64(value) } else { libjs.js_null() }
	}, unsafe { nil })
	for method in ['write', 'close', 'abort'] {
		host.method_attributes(mut prototype, method, 0, fn [host, method] (mut vm libjs.VM) !libjs.Value {
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			mut writer := host.stream_writer_receiver(mut vm) or { return owner.reject_stream_operation(mut vm, err) }
			promise := match method {
				'write' { writer.write(streams.runtime_value(host.stream_webidl_value(vm.argument(0)))) }
				'abort' { writer.abort(streams.runtime_value(host.stream_webidl_value(vm.argument(0)))) }
				else { writer.close() }
			}
			return owner.wrap_stream_promise(mut vm, promise.as_webidl_promise())
		}, stream_method_attributes)
	}
	host.method_attributes(mut prototype, 'releaseLock', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut writer := host.stream_writer_receiver(mut vm)!
		writer.release_lock()
		return libjs.js_undefined()
	}, stream_method_attributes)
}
