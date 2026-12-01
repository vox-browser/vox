// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import css
import libjs
import platform

fn (mut host Host) wrap_linked_sheet(native &css.CSSStyleSheet) libjs.Value {
	if wrapper := host.linked_sheet_wrappers[voidptr(native)] { return libjs.Value.from_object(wrapper) }
	mut object := libjs.Object.create(host.realm, host.linked_sheet_prototype)
	object.class_name = 'CSSStyleSheet'
	host.linked_sheets[voidptr(object)] = native
	host.linked_sheet_wrappers[voidptr(native)] = object
	return libjs.Value.from_object(object)
}

fn (host &Host) linked_sheet_receiver(mut vm libjs.VM) !&css.CSSStyleSheet {
	host.require_open(mut vm)!
	value := vm.this_value()
	if value.is_object() {
		if sheet := host.linked_sheets[voidptr(value.as_object())] { return sheet }
	}
	return vm.throw_error(.type_error, 'Expected a CSSStyleSheet')
}

fn (mut host Host) install_link_stylesheets() {
	mut vm := host.vm
	mut prototype := libjs.Object.create(host.realm, host.realm.object_prototype)
	host.linked_sheet_prototype = prototype
	prototype.define_direct_property(libjs.PropertyName.from_symbol(vm.well_known_symbol_to_string_tag()),
		libjs.Value.from_string(vm.create_string_from_str('CSSStyleSheet')), libjs.attribute_configurable)
	for name in ['href', 'ownerNode', 'parentStyleSheet', 'title', 'type', 'disabled'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			native := host.linked_sheet_receiver(mut vm)!
			if name == 'disabled' { return libjs.Value.from_bool(native.base.disabled) }
			if name == 'type' { return libjs.Value.from_string(vm.create_string_from_str(native.type_())) }
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			if name == 'ownerNode' {
				return if node := native.base.owner_node { owner.wrap_node(node.as_node()) } else { libjs.js_null() }
			}
			if name == 'parentStyleSheet' {
				return if parent := native.base.parent_style_sheet { owner.wrap_linked_sheet(parent) } else { libjs.js_null() }
			}
			text := if name == 'title' { native.base.title_for_bindings() } else { native.href() }
			return if value := text { libjs.Value.from_string(vm.create_string_from_str(value)) } else { libjs.js_null() }
		}, if name == 'disabled' {
			fn [host] (mut vm libjs.VM) !libjs.Value {
				mut native := unsafe { &css.CSSStyleSheet(host.linked_sheet_receiver(mut vm)!) }
				persistent := platform.enter_persistent()
				defer { platform.leave_persistent(persistent) }
				native.set_disabled(vm.argument(0).to_boolean())
				mut owner := unsafe { &Host(host) }
				owner.changed()
				return libjs.js_undefined()
			}
		} else { unsafe { nil } })
	}
	mut link := host.html_element_prototypes['HTMLLinkElement'] or { panic('Missing HTMLLinkElement prototype') }
	host.install_html_attribute_reflection(mut link, 'link', {'rel': 'rel', 'as': 'as', 'media': 'media', 'type': 'type'}, {'disabled': 'disabled'})
	host.accessor(mut link, 'crossOrigin', fn [host] (mut vm libjs.VM) !libjs.Value {
		element := host.form_control_receiver(mut vm, 'link')!
		value := element.get_attribute('crossorigin') or { return libjs.js_null() }
		return libjs.Value.from_string(vm.create_string_from_str(if value.to_lower() == 'use-credentials' { 'use-credentials' } else { 'anonymous' }))
	}, fn [host] (mut vm libjs.VM) !libjs.Value {
		mut element := host.form_control_receiver(mut vm, 'link')!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		value := vm.argument(0)
		if value.is_nullish() { element.remove_attribute('crossorigin') }
		else { element.set_attribute_value('crossorigin', value.to_primitive_string(mut vm)!.str()) }
		mut owner := unsafe { &Host(host) }
		owner.finish_form_mutation()
		return libjs.js_undefined()
	})
	host.accessor(mut link, 'sheet', fn [host] (mut vm libjs.VM) !libjs.Value {
		element := host.form_control_receiver(mut vm, 'link')!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut storage := element.document().enter_native_storage()
		sheet := css.style_sheet_for_owner_node(element.document(), element)
		storage.finish()
		native := sheet or { return libjs.js_null() }
		mut owner := unsafe { &Host(host) }
		return owner.wrap_linked_sheet(native)
	}, unsafe { nil })
}
