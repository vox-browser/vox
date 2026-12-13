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

// -webkit-box-flex is parsed as flex-grow. In the legacy model it supplies
// both flex factors, so the default zero factor also disables shrinking.
@[inline]
fn flex_used_shrink_factor(computed &css.ComputedValues, legacy_webkit_box bool) f32 {
	if legacy_webkit_box {
		return computed.flex_grow()
	}
	return computed.flex_shrink()
}
