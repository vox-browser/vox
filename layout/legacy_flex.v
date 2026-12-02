// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause

module layout

import css

// Legacy -webkit-box containers are always single-line. Keep the computed
// flex-wrap value available to CSSOM and override only its layout use.
fn flex_used_wrap(computed &css.ComputedValues) css.FlexWrap {
	wrap := computed.flex_wrap()
	if wrap != .nowrap && computed.display().is_webkit_box_inside() {
		return .nowrap
	}
	return wrap
}

fn flex_item_uses_legacy_webkit_box(item &Node) bool {
	container := item.parent() or { return false }
	return container.display().is_webkit_box_inside()
}

// -webkit-box-flex is parsed as flex-grow. In the legacy model it supplies
// both flex factors, so the default zero factor also disables shrinking.
fn flex_used_shrink_factor(item &Node) f32 {
	computed := item.computed_values()
	if flex_item_uses_legacy_webkit_box(item) {
		return computed.flex_grow()
	}
	return computed.flex_shrink()
}
