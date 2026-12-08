// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import libjs
import platform

fn (host &Host) time_ranges_data(mut vm libjs.VM, key libjs.PrivateName) !&libjs.ArrayObject {
	host.require_open(mut vm)!
	if vm.this_value().is_object() {
		if data := vm.this_value().as_object().private_element_find(key) {
			return data.value.as_object().array_object or { return error('Missing TimeRanges data') }
		}
	}
	return vm.throw_error(.type_error, 'Expected a TimeRanges object')
}

fn (mut host Host) install_media_time_ranges(mut media_prototype libjs.Object) {
	mut vm := host.vm
	mut prototype := libjs.Object.create(host.realm, host.realm.object_prototype)
	mut global := host.realm.global_object_record()
	mut private_environment := libjs.PrivateEnvironment.create(mut vm, none)
	description := libjs.utf16_string('TimeRanges data')
	private_environment.add_private_name(description)
	key := private_environment.resolve_private_identifier(description)

	mut constructor := libjs.NativeFunction.create_constructor(mut vm, host.realm,
		host.realm.function_prototype,
		fn (mut vm libjs.VM) !libjs.Value { return vm.throw_error(.type_error, 'Illegal TimeRanges constructor') },
		fn (mut vm libjs.VM, _ &libjs.Object) !&libjs.Object { return vm.throw_error(.type_error, 'Illegal TimeRanges constructor') },
		0, libjs.PropertyName.from_str('TimeRanges')).object
	constructor.define_direct_property(libjs.PropertyName.from_str('prototype'), libjs.Value.from_object(prototype), 0)
	prototype.define_direct_property(libjs.PropertyName.from_str('constructor'), libjs.Value.from_object(constructor),
		libjs.attribute_writable | libjs.attribute_configurable)
	prototype.define_direct_property(libjs.PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()),
		libjs.Value.from_string(vm.create_string_from_str('TimeRanges')), libjs.attribute_configurable)
	global.define_direct_property(libjs.PropertyName.from_str('TimeRanges'), libjs.Value.from_object(constructor),
		libjs.attribute_writable | libjs.attribute_configurable)

	host.accessor(mut prototype, 'length', fn [host, key] (mut vm libjs.VM) !libjs.Value {
		data := host.time_ranges_data(mut vm, key)!
		return libjs.Value.from_f64(f64(data.length / 2))
	}, unsafe { nil })
	for name in ['start', 'end'] {
		host.method_attributes(mut prototype, name, 1, fn [host, key, name] (mut vm libjs.VM) !libjs.Value {
			data := host.time_ranges_data(mut vm, key)!
			if vm.argument_count() == 0 { return vm.throw_error(.type_error, name + ' requires a range index') }
			index := vm.argument(0).to_u32(mut vm)!
			if index >= data.length / 2 {
				mut owner := unsafe { &Host(host) }
				return owner.dom_error(mut vm, error('IndexSizeError: TimeRanges index is out of bounds'))
			}
			mut array := data.object
			offset := if name == 'start' { u32(0) } else { u32(1) }
			return array.get(mut vm, libjs.PropertyName.from_number(index * 2 + offset))
		}, libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable)
	}
	for name in ['buffered', 'played', 'seekable'] {
		host.accessor(mut media_prototype, name, fn [host, key, prototype, name] (mut vm libjs.VM) !libjs.Value {
			media := host.media_element_receiver(mut vm)!
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			ranges := match name {
				'buffered' { media.buffered() }
				'played' { media.played() }
				else { media.seekable() }
			}
			// The snapshot belongs to this JS object so querying progress does
			// not accumulate wrappers in a document-wide registry.
			mut values := []libjs.Value{cap: int(ranges.length()) * 2}
			for index in u32(0) .. ranges.length() {
				vm.consume_execution_budget()!
				values << libjs.Value.from_f64(ranges.start(index)!)
				values << libjs.Value.from_f64(ranges.end(index)!)
			}
			data := libjs.ArrayObject.create_from(mut vm, host.realm, values, host.realm.array_prototype_record())!
			mut object := libjs.Object.create(host.realm, prototype)
			object.class_name = 'TimeRanges'
			object.private_field_add(mut vm, key, libjs.Value.from_object(data.object))!
			return libjs.Value.from_object(object)
		}, unsafe { nil })
	}
}
