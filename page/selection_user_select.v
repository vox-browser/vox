// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module page

import css
import dom

struct UserSelectionBoundaries {
	anchor dom.BoundaryPoint
	focus  dom.BoundaryPoint
}

fn node_is_before(node &dom.Node, other &dom.Node) bool {
	return node.compare_document_position(other) & dom.document_position_following != 0
}

fn boundary_outside_node(node &dom.Node, after bool) ?dom.BoundaryPoint {
	parent := node.parent() or { return none }
	return dom.BoundaryPoint{
		node:   parent
		offset: node.index() + if after { 1 } else { 0 }
	}
}

// EventHandler.cpp::set_user_selection. Keep endpoints as DOM boundary points:
// preorder neighbors can land on the wrong side of a boxless ancestor.
fn clamp_user_selection(initial_anchor dom.BoundaryPoint, initial_focus dom.BoundaryPoint,
	initial_user_select css.UserSelect) ?UserSelectionBoundaries {
	mut anchor := initial_anchor
	mut focus := initial_focus
	if voidptr(anchor.node.root()) != voidptr(focus.node.root()) { return none }
	mut user_select := initial_user_select
	if voidptr(focus.node) != voidptr(anchor.node) {
		mut contain := anchor.node
		for (!contain.is_element() || contain.user_select_used_value() != .contain)
			&& !contain.is_inclusive_ancestor_of(focus.node) {
			contain = contain.parent() or { break }
		}
		if contain.is_element() && contain.user_select_used_value() == .contain
			&& !contain.is_inclusive_ancestor_of(focus.node) {
			focus = dom.BoundaryPoint{
				node:   contain
				offset: if node_is_before(focus.node, contain) { 0 } else { contain.length() }
			}
			user_select = .contain
		} else {
			common_ancestor := contain
			contain = focus.node
			for (!contain.is_element() || contain.user_select_used_value() != .contain)
				&& voidptr(contain) != voidptr(common_ancestor) {
				contain = contain.parent() or { break }
			}
			if contain.is_element() && contain.user_select_used_value() == .contain
				&& !contain.is_inclusive_ancestor_of(anchor.node) {
				focus = boundary_outside_node(contain, node_is_before(contain, anchor.node)) or {
					return none
				}
				user_select = .contain
			}
		}
	}

	match user_select {
		.none_ {
			if voidptr(anchor.node) == voidptr(focus.node) { return none }
			for {
				parent := focus.node.parent() or { break }
				if parent.user_select_used_value() != .none_ { break }
				focus.node = parent
			}
			focus = boundary_outside_node(focus.node, node_is_before(focus.node, anchor.node)) or {
				return none
			}
		}
		.all {
			for {
				parent := focus.node.parent() or { break }
				if parent.user_select_used_value() != .all { break }
				if voidptr(anchor.node) == voidptr(focus.node) { anchor.node = parent }
				focus.node = parent
			}
			if voidptr(anchor.node) == voidptr(focus.node) {
				if anchor.offset > focus.offset {
					anchor.offset = focus.node.length()
					focus.offset = 0
				} else {
					anchor.offset = 0
					focus.offset = focus.node.length()
				}
			} else {
				focus.offset = if node_is_before(focus.node, anchor.node) {
					0
				} else {
					focus.node.length()
				}
			}
		}
		.contain, .text, .auto_ {}
	}
	return UserSelectionBoundaries{ anchor: anchor, focus: focus }
}

fn set_dom_user_selection(selection &dom.Selection, anchor dom.BoundaryPoint,
	focus dom.BoundaryPoint, user_select css.UserSelect) bool {
	boundaries := clamp_user_selection(anchor, focus, user_select) or { return false }
	mut mutable_selection := unsafe { &dom.Selection(selection) }
	mutable_selection.set_base_and_extent(boundaries.anchor.node, boundaries.anchor.offset,
		boundaries.focus.node, boundaries.focus.offset) or { return false }
	return true
}
