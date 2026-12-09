module layout

import os

const retain_text_control_measurement_rejections = os.getenv('VOX_RETAIN_TEXT_CONTROL_MEASUREMENT_REJECTIONS') != ''

// Within-pass measurement snapshots admit the UA editor tree of a textarea or
// text input and its empty-editable text. That tree is built before layout and
// its text, styles and identities are validated like any other input; its
// empty line box lives in the editor's UsedValues.
fn measurement_text_control_internal(node &Node) bool {
	return !retain_text_control_measurement_rejections && text_control_containing(node) != none
}

// Committed layout of a text control records its inner layout for typing
// relayout (text_control_relayout.v). A restored snapshot would skip that
// record, so only disposable probes consume these snapshots.
fn measurement_inputs_have_text_controls(inputs []RetainedInlineInput) bool {
	for input in inputs {
		if text_control_host(input.node) || input.node.is_in_ua_internal_shadow_tree() { return true }
	}
	return false
}
