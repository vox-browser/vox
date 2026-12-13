@[has_globals]
module layout

import css
import os

const disable_relative_flow_layout_reuse = os.getenv('VOX_DISABLE_RELATIVE_FLOW_LAYOUT_REUSE') != ''
const retain_zero_relative_inset_rejections = os.getenv('VOX_RETAIN_ZERO_RELATIVE_INSET_REJECTIONS') != ''
const relative_flow_layout_diagnostics = os.getenv('VOX_RELATIVE_FLOW_LAYOUT_DIAGNOSTICS') != ''

__global relative_flow_layout_reported bool

fn retained_layout_position_is_unshifted(node &Node) bool {
	styled := node.as_node_with_style() or { return true }
	computed := styled.computed_values()
	position := computed.position()
	if position == .static_ { return true }
	if disable_relative_flow_layout_reuse || position != .relative { return false }
	// Relative insets that are each auto or a zero length leave normal-flow
	// geometry unchanged: whichever of a pair applies, its offset is zero.
	// Absolute descendants still reject the enclosing cache during recursive
	// collection; other insets and sticky offsets keep the normal algorithm.
	insets := computed.inset()
	return relative_inset_has_no_offset(insets.top()) && relative_inset_has_no_offset(insets.right())
		&& relative_inset_has_no_offset(insets.bottom()) && relative_inset_has_no_offset(insets.left())
}

fn relative_inset_has_no_offset(inset css.LengthPercentageOrAuto) bool {
	return inset.is_auto() || (!retain_zero_relative_inset_rejections && inset.is_length()
		&& inset.length().raw_value() == 0)
}

fn report_relative_flow_layout_reuse(inputs []RetainedInlineInput) {
	if !relative_flow_layout_diagnostics || relative_flow_layout_reported { return }
	for input in inputs {
		if input.node.is_positioned() {
			relative_flow_layout_reported = true
			eprintln('Vox relative flow layout: reused unshifted positioned geometry')
			return
		}
	}
}
