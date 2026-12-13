// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import libjs
import platform

const range_attributes = libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable

fn (mut host Host) wrap_range(native &dom.Range, prototype &libjs.Object) &libjs.Object {
	mut object := libjs.Object.create(host.realm, prototype)
	object.class_name = 'Range'
	host.ranges[voidptr(object)] = native
	return object
}

fn (host &Host) range_receiver(mut vm libjs.VM) !&dom.Range {
	host.require_open(mut vm)!
	receiver := vm.this_value()
	if receiver.is_object() {
		if range := host.ranges[voidptr(receiver.as_object())] { return range }
	}
	return vm.throw_error(.type_error, 'Expected a Range')
}

fn (mut host Host) install_ranges() {
	mut vm := host.vm
	mut abstract := libjs.Object.create(host.realm, host.realm.object_prototype)
	mut prototype := libjs.Object.create(host.realm, abstract)
	host.range_prototype = prototype
	base := libjs.NativeFunction.create_constructor(mut vm, host.realm, host.realm.function_prototype,
		fn (mut vm libjs.VM) !libjs.Value { return vm.throw_error(.type_error, 'Illegal AbstractRange constructor') },
		fn (mut vm libjs.VM, _ &libjs.Object) !&libjs.Object { return vm.throw_error(.type_error, 'Illegal AbstractRange constructor') },
		0, libjs.PropertyName.from_str('AbstractRange')).object
	construct := fn [host] (mut vm libjs.VM, target &libjs.Object) !&libjs.Object {
		host.require_open(mut vm)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		parent := target.get(mut vm, libjs.PropertyName.from_str('prototype'))!
		mut owner := unsafe { &Host(host) }
		return owner.wrap_range(host.document.create_range(), if parent.is_object() { parent.as_object() } else { host.range_prototype })
	}
	host.closures << voidptr(construct)
	ctor := libjs.NativeFunction.create_constructor(mut vm, host.realm, base,
		fn (mut vm libjs.VM) !libjs.Value { return vm.throw_error(.type_error, 'Range requires new') },
		construct, 0, libjs.PropertyName.from_str('Range')).object
	mut global := host.realm.global_object_record()
	for name, pair in {'AbstractRange': [base, abstract], 'Range': [ctor, prototype]} {
		mut constructor, mut target := pair[0], pair[1]
		constructor.define_direct_property(libjs.PropertyName.from_str('prototype'), libjs.Value.from_object(target), 0)
		target.define_direct_property(libjs.PropertyName.from_str('constructor'), libjs.Value.from_object(constructor), libjs.attribute_writable | libjs.attribute_configurable)
		target.define_direct_property(libjs.PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()),
			libjs.Value.from_string(vm.create_string_from_str(name)), libjs.attribute_configurable)
		global.define_direct_property(libjs.PropertyName.from_str(name), libjs.Value.from_object(constructor), libjs.attribute_writable | libjs.attribute_configurable)
	}
	mut document := host.document_prototype
	host.method_attributes(mut document, 'createRange', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		native := host.document_receiver(mut vm)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		return libjs.Value.from_object(owner.wrap_range(native.create_range(), host.range_prototype))
	}, range_attributes)
	for name in ['startContainer', 'endContainer', 'startOffset', 'endOffset', 'collapsed', 'commonAncestorContainer'] {
		mut target := if name == 'commonAncestorContainer' { prototype } else { abstract }
		host.accessor(mut target, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			native := host.range_receiver(mut vm)!
			mut owner := unsafe { &Host(host) }
			return match name {
				'startContainer' { owner.wrap_node(native.start_container()) }
				'endContainer' { owner.wrap_node(native.end_container()) }
				'startOffset' { libjs.Value.from_f64(f64(native.start_offset())) }
				'endOffset' { libjs.Value.from_f64(f64(native.end_offset())) }
				'collapsed' { libjs.Value.from_bool(native.collapsed()) }
				else { owner.wrap_node(native.common_ancestor_container()) }
			}
		}, unsafe { nil })
	}
	host.install_range_methods(mut prototype)
}

fn (mut host Host) install_range_methods(mut prototype libjs.Object) {
	for name in ['setStart', 'setEnd', 'setStartBefore', 'setStartAfter', 'setEndBefore', 'setEndAfter',
		'selectNode', 'selectNodeContents', 'intersectsNode', 'surroundContents', 'insertNode'] {
		length := if name in ['setStart', 'setEnd'] { 2 } else { 1 }
		host.method_attributes(mut prototype, name, length, fn [host, name, length] (mut vm libjs.VM) !libjs.Value {
			mut native := host.range_receiver(mut vm)!
			if vm.argument_count() < u32(length) { return vm.throw_error(.type_error, '${name} requires ${length} arguments') }
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			node := host.tree_node_argument(mut vm, vm.argument(0))!
			match name {
				'setStart' { native.set_start(node, int(vm.argument(1).to_u32(mut vm)!)) or { return owner.dom_error(mut vm, err) } }
				'setEnd' { native.set_end(node, int(vm.argument(1).to_u32(mut vm)!)) or { return owner.dom_error(mut vm, err) } }
				'setStartBefore' { native.set_start_before(node) or { return owner.dom_error(mut vm, err) } }
				'setStartAfter' { native.set_start_after(node) or { return owner.dom_error(mut vm, err) } }
				'setEndBefore' { native.set_end_before(node) or { return owner.dom_error(mut vm, err) } }
				'setEndAfter' { native.set_end_after(node) or { return owner.dom_error(mut vm, err) } }
				'selectNode' { native.select_node(node) or { return owner.dom_error(mut vm, err) } }
				'selectNodeContents' { native.select_node_contents(node) or { return owner.dom_error(mut vm, err) } }
				'intersectsNode' { return libjs.Value.from_bool(native.intersects_node(node)) }
				'surroundContents', 'insertNode' {
					defer { owner.drain_custom_elements(); owner.changed() }
					if name == 'surroundContents' { native.surround_contents(node) or { return owner.dom_error(mut vm, err) } }
					else { native.insert_node(node) or { return owner.dom_error(mut vm, err) } }
				}
				else {}
			}
			return libjs.js_undefined()
		}, range_attributes)
	}
	for name in ['cloneContents', 'extractContents', 'deleteContents', 'cloneRange', 'toString', 'collapse', 'detach'] {
		host.method_attributes(mut prototype, name, 0, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			mut native := host.range_receiver(mut vm)!
			if name == 'toString' { return libjs.Value.from_string(vm.create_string_from_str(native.to_string())) }
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			match name {
				'cloneRange' { return libjs.Value.from_object(owner.wrap_range(native.clone_range(), host.range_prototype)) }
				'cloneContents' {
					fragment := native.clone_contents() or { return owner.dom_error(mut vm, err) }
					return owner.wrap_node(unsafe { &dom.Node(fragment) })
				}
				'extractContents' {
					defer { owner.drain_custom_elements(); owner.changed() }
					fragment := native.extract_contents() or { return owner.dom_error(mut vm, err) }
					return owner.wrap_node(unsafe { &dom.Node(fragment) })
				}
				'deleteContents' {
					defer { owner.drain_custom_elements(); owner.changed() }
					native.delete_contents() or { return owner.dom_error(mut vm, err) }
				}
				'collapse' { native.collapse(vm.argument(0).to_boolean()) }
				'detach' { native.detach() }
				else {}
			}
			return libjs.js_undefined()
		}, range_attributes)
	}
}

fn (mut host Host) close_ranges() {
	for _, mut native in host.ranges { native.finalize() }
	host.ranges.clear()
}
