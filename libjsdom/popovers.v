// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import html
import libjs
import os
import platform

const disable_libjs_popovers = os.getenv('VOX_DISABLE_LIBJS_POPOVERS') == '1'

fn (host &Host) popover_element_argument(mut vm libjs.VM, value libjs.Value) !&dom.Element {
	if value.is_object() {
		if node := host.nodes[voidptr(value.as_object())] {
			if element := node.as_element() { return element }
		}
	}
	return vm.throw_error(.type_error, 'Expected an Element')
}

fn (host &Host) popover_options(mut vm libjs.VM, toggle bool) !html.TogglePopoverOptions {
	value := vm.argument(0)
	if value.is_nullish() { return html.TogglePopoverOptions{} }
	if !value.is_object() {
		if !toggle { return vm.throw_error(.type_error, 'Expected ShowPopoverOptions') }
		return html.TogglePopoverOptions{force: value.to_boolean()}
	}
	mut options := html.TogglePopoverOptions{}
	source := text_encoding_member(mut vm, value, 'source')!
	if !source.is_undefined() {
		element := host.form_data_element(mut vm, source, false)!
		options = html.TogglePopoverOptions{source: unsafe { &dom.HTMLElement(element) }}
	}
	if toggle {
		force := text_encoding_member(mut vm, value, 'force')!
		if !force.is_undefined() {
			return html.TogglePopoverOptions{source: options.source, force: force.to_boolean()}
		}
	}
	return options
}

fn (mut host Host) install_popovers() {
	for tag, interface_name in {'button': 'HTMLButtonElement', 'input': 'HTMLInputElement'} {
		mut control := host.html_element_prototypes[interface_name] or { continue }
		host.install_popover_invoker(mut control, tag)
	}
	mut prototype := host.html_element_prototype
	for event_type in ['beforetoggle', 'toggle'] {
		host.install_target_event_handler(mut prototype, 'on' + event_type, event_type,
			fn [host] (mut vm libjs.VM) !&dom.EventTarget {
				return unsafe { &dom.EventTarget(host.html_element_receiver(mut vm)!) }
			})
	}
	host.accessor(mut prototype, 'popover', fn [host] (mut vm libjs.VM) !libjs.Value {
		element := host.html_element_receiver(mut vm)!
		return if state := html.html_element_popover(element) {
			libjs.Value.from_string(vm.create_string_from_str(state))
		} else { libjs.js_null() }
	}, fn [host] (mut vm libjs.VM) !libjs.Value {
		element := host.html_element_receiver(mut vm)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		value := vm.argument(0)
		state := if value.is_nullish() { ?string(none) } else { ?string(value.to_primitive_string(mut vm)!.str()) }
		html.html_element_set_popover(element, state)
		mut owner := unsafe { &Host(host) }
		owner.drain_custom_elements()
		owner.changed()
		return libjs.js_undefined()
	})
	for name in ['showPopover', 'hidePopover', 'togglePopover'] {
		host.method_attributes(mut prototype, name, 0, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			element := host.html_element_receiver(mut vm)!
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			defer { owner.changed() }
			if name == 'hidePopover' {
				html.html_element_hide_popover_for_bindings(element) or { return owner.dom_error(mut vm, err) }
			} else {
				options := host.popover_options(mut vm, name == 'togglePopover')!
				if name == 'togglePopover' {
					shown := html.html_element_toggle_popover(element, options) or { return owner.dom_error(mut vm, err) }
					return libjs.Value.from_bool(shown)
				}
				html.html_element_show_popover_for_bindings(element, html.ShowPopoverOptions{
					source: options.source
				}) or { return owner.dom_error(mut vm, err) }
			}
			return libjs.js_undefined()
		}, libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable)
	}
}

fn (mut host Host) install_popover_invoker(mut prototype libjs.Object, tag string) {
	host.accessor(mut prototype, 'popoverTargetAction', fn [host, tag] (mut vm libjs.VM) !libjs.Value {
		element := host.form_control_receiver(mut vm, tag)!
		value := form_enum_value(element.get_attribute_value('popovertargetaction'), ['show', 'hide'], 'toggle')
		return libjs.Value.from_string(vm.create_string_from_str(value))
	}, fn [host, tag] (mut vm libjs.VM) !libjs.Value {
		mut element := host.form_control_receiver(mut vm, tag)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		element.set_attribute_value('popovertargetaction', vm.argument(0).to_primitive_string(mut vm)!.str())
		mut owner := unsafe { &Host(host) }
		owner.drain_custom_elements()
		owner.changed()
		return libjs.js_undefined()
	})
	host.accessor(mut prototype, 'popoverTargetElement', fn [host, tag] (mut vm libjs.VM) !libjs.Value {
		element := host.form_control_receiver(mut vm, tag)!
		mut owner := unsafe { &Host(host) }
		if target := element.popover_target_element() {
			if !target.as_node().root().is_shadow_including_inclusive_ancestor_of(element.as_node()) {
				return libjs.js_null()
			}
			return owner.wrap_node(target.as_node())
		}
		id := element.get_attribute_value('popovertarget')
		if id == '' { return libjs.js_null() }
		root := unsafe { &dom.ParentNode(element.as_node().root()) }
		target := root.get_element_by_id(id) or { return libjs.js_null() }
		return owner.wrap_node(target.as_node())
	}, fn [host, tag] (mut vm libjs.VM) !libjs.Value {
		mut element := host.form_control_receiver(mut vm, tag)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		if vm.argument(0).is_nullish() {
			element.remove_attribute('popovertarget')
			element.set_popover_target_element(none)
		} else {
			target := host.popover_element_argument(mut vm, vm.argument(0))!
			element.set_attribute_value('popovertarget', '')
			element.set_popover_target_element(target)
		}
		mut owner := unsafe { &Host(host) }
		owner.drain_custom_elements()
		owner.changed()
		return libjs.js_undefined()
	})
}
