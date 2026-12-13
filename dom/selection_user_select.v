// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module dom

// DOM computed styles mirror this enum because DOM cannot import CSS.
pub enum CSSUserSelect as u8 {
	auto_
	text
	none_
	contain
	all
}

fn user_select_element(node &Node) ?&Element {
	if element := node.as_element() { return element }
	if node.is_text() { return node.flat_tree_parent_element() }
	return none
}

fn user_select_form_control_is_mutable(element &Element) bool {
	local_name := element.local_name()
	if local_name !in ['input', 'textarea'] || element.is_actually_disabled() {
		return false
	}
	if !element.has_attribute('readonly') { return true }
	if local_name == 'textarea' { return false }
	return element.get_attribute_value('type').trim_space().to_lower() !in ['', 'text', 'search',
		'tel', 'url', 'email', 'password', 'date', 'month', 'week', 'time', 'datetime-local', 'number']
}

fn local_user_select_used_value(element &Element) ?CSSUserSelect {
	computed := element.el_computed_properties() or { return CSSUserSelect.none_ }
	if element.as_node().is_editing_host() || user_select_form_control_is_mutable(element) {
		return .contain
	}
	if computed.user_select_ != .auto_ { return computed.user_select_ }
	return none
}

fn inherited_user_select_used_value(value CSSUserSelect) CSSUserSelect {
	return if value == .all || value == .none_ { value } else { .text }
}

fn user_select_from_ancestors(parent_element ?&Element) CSSUserSelect {
	mut ancestor := parent_element
	for ancestor != none {
		parent := ancestor or { break }
		if value := local_user_select_used_value(parent) {
			return inherited_user_select_used_value(value)
		}
		ancestor = parent.element_to_inherit_style_from(none)
	}
	return .text
}

// https://drafts.csswg.org/css-ui/#propdef-user-select
// Resolve through style inheritance ancestry, including slots and boxless
// display:contents elements, rather than through the layout tree.
pub fn (node &Node) user_select_used_value() CSSUserSelect {
	if !node.is_element() && !node.is_text() { return .text }
	element := user_select_element(node) or { return .none_ }
	if value := local_user_select_used_value(element) { return value }
	return user_select_from_ancestors(element.element_to_inherit_style_from(none))
}

// Layout attachment already resolved its parent. Reuse it only when it is
// also the DOM style parent; boxless or slotted ancestry needs the DOM walk.
pub fn (node &Node) user_select_used_value_with_parent(parent &Element,
	parent_used CSSUserSelect) CSSUserSelect {
	if !node.is_element() && !node.is_text() { return .text }
	element := user_select_element(node) or { return .none_ }
	if node.is_text() && voidptr(element) == voidptr(parent) { return parent_used }
	if value := local_user_select_used_value(element) { return value }
	dom_parent := element.element_to_inherit_style_from(none)
	if style_parent := dom_parent {
		if voidptr(style_parent) == voidptr(parent) {
			return inherited_user_select_used_value(parent_used)
		}
	}
	return user_select_from_ancestors(dom_parent)
}
