// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import libjs
import streams
import webidl

const stream_method_attributes = libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable

fn (mut host Host) define_stream_interface(mut prototype libjs.Object, name string, length int, construct libjs.NativeConstructPointer) {
	mut vm := host.vm
	call := fn [name] (mut vm libjs.VM) !libjs.Value { return vm.throw_error(.type_error, '${name} requires new') }
	host.closures << voidptr(call)
	host.closures << voidptr(construct)
	mut constructor := libjs.NativeFunction.create_constructor(mut vm, host.realm, host.realm.function_prototype,
		call, construct, f64(length), libjs.PropertyName.from_str(name)).object
	prototype.define_direct_property(libjs.PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()),
		libjs.Value.from_string(vm.create_string_from_str(name)), libjs.attribute_configurable)
	constructor.define_direct_property(libjs.PropertyName.from_str('prototype'), libjs.Value.from_object(&prototype), 0)
	prototype.define_direct_property(libjs.PropertyName.from_str('constructor'), libjs.Value.from_object(constructor),
		libjs.attribute_writable | libjs.attribute_configurable)
	mut global := host.realm.global_object_record()
	global.define_direct_property(libjs.PropertyName.from_str(name), libjs.Value.from_object(constructor),
		libjs.attribute_writable | libjs.attribute_configurable)
}

fn (mut host Host) pipeline_strategy(mut vm libjs.VM, value libjs.Value) !streams.QueuingStrategy {
	text_encoding_dictionary(mut vm, value)!
	high_water_mark := text_encoding_member(mut vm, value, 'highWaterMark')!
	hwm := if high_water_mark.is_undefined() { ?f64(none) } else { ?f64(high_water_mark.to_number(mut vm)!.as_double()) }
	size := stream_callback_member(mut vm, value, 'size')!
	if size.is_undefined() { return streams.QueuingStrategy{high_water_mark: hwm} }
	callback := &StreamSourceBinding{host: &host, size: size}
	host.stream_sources[voidptr(callback)] = callback
	return streams.QueuingStrategy{high_water_mark: hwm, size_object: streams.SizeAlgorithmObject(callback)}
}

fn (mut host Host) pipeline_callback(callback libjs.Value) ?webidl.CallbackType {
	if callback.is_undefined() { return none }
	invoke := fn [mut host, callback] (receiver webidl.Value, arguments []webidl.Value) !webidl.Value {
		mut output := &StreamSourceResult{}
		host.stream_entry(fn [mut host, callback, receiver, arguments, mut output] (mut vm libjs.VM) !libjs.Value {
			this_value := host.abort_reason_value(mut vm, receiver)!
			mut args := []libjs.Value{cap: arguments.len}
			for argument in arguments { args << host.pipeline_argument(mut vm, argument)! }
			result := libjs.call(mut vm, callback, this_value, args)!
			output.promise = host.adopt_stream_callback_result(mut vm, result)!
			return libjs.js_undefined()
		}) or { return webidl.throw_value(host.stream_webidl_value(host.fetch_error_value(mut host.vm, err))) }
		result := output.promise or { return error('TypeError: Stream callback could not run') }
		return webidl.promise_value(result)
	}
	host.closures << voidptr(invoke)
	return webidl.CallbackType{callback: invoke}
}

fn (mut host Host) pipeline_argument(mut vm libjs.VM, value webidl.Value) !libjs.Value {
	if value.kind == .platform_object {
		if value.platform_interfaces.contains('TransformStreamDefaultController') {
			return host.wrap_transform_controller(unsafe { &streams.TransformStreamDefaultController(voidptr(value.opaque_id)) })
		}
		if value.platform_interfaces.contains('WritableStreamDefaultController') {
			return host.wrap_writable_controller(unsafe { &streams.WritableStreamDefaultController(voidptr(value.opaque_id)) })
		}
	}
	if buffer := value.buffer_value {
		charge_buffer_source_work(mut vm, u64(buffer.byte_length()))!
		return host.uint8_array_from_bytes(webidl.get_buffer_source_copy(buffer))
	}
	if value.kind == .sequence {
		mut items := []libjs.Value{cap: value.sequence_value.len}
		for item in value.sequence_value {
			vm.consume_execution_budget()!
			items << host.pipeline_argument(mut vm, item)!
		}
		return libjs.Value.from_object(libjs.ArrayObject.create_from(mut vm, host.realm, items, host.realm.array_prototype_record())!.object)
	}
	return host.stream_error_value(mut vm, value)
}

fn (mut host Host) reject_stream_operation(mut vm libjs.VM, err IError) !libjs.Value {
	capability := libjs.new_promise_capability(mut vm, libjs.Value.from_object(host.realm.promise_constructor_record()))!
	capability.settle_value(mut vm, true, host.fetch_error_value(mut vm, err))!
	return capability.promise
}
