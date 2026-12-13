@[has_globals]
module layout

import css
import os

const retain_absolute_measurement_layout = os.getenv('VOX_RETAIN_ABSOLUTE_MEASUREMENT_LAYOUT') != ''
const retain_calculated_absolute_measurement_insets = os.getenv('VOX_RETAIN_CALCULATED_ABSOLUTE_MEASUREMENT_INSETS') != ''
const absolute_measurement_diagnostics = os.getenv('VOX_ABSOLUTE_MEASUREMENT_DIAGNOSTICS') != ''
const retain_absolute_root_measurements = os.getenv('VOX_RETAIN_ABSOLUTE_ROOT_MEASUREMENTS') != ''
const absolute_root_measurement_diagnostics = os.getenv('VOX_ABSOLUTE_ROOT_MEASUREMENT_DIAGNOSTICS') != ''
const disable_absolute_pseudo_measurements = os.getenv('VOX_DISABLE_ABSOLUTE_PSEUDO_MEASUREMENTS') != ''
const absolute_pseudo_measurement_diagnostics = os.getenv('VOX_ABSOLUTE_PSEUDO_MEASUREMENT_DIAGNOSTICS') != ''

__global absolute_measurement_reported bool
__global absolute_root_measurement_reported bool
__global absolute_pseudo_measurement_reported bool

// Ordinary absolute descendants do not participate in grid/flex sizing. The
// within-pass snapshot owns their static-position records; final absolute
// sizing/positioning still runs. Do not extend persistent caches or include
// specialized element/anchor behavior here. A measured root's outer sizes and
// percentage bases belong to the complete measurement key and its caller.
fn measurement_absolute_descendant_is_reusable(node &Node) bool {
	if retain_absolute_measurement_layout || node.computed_values().position() != .absolute
		|| node.is_replaced_box() || node.is_svg_box() { return false }
	// Before/after content is already materialized and validated by the shared
	// collector. Its ordinary non-replaced box has the same positioning inputs;
	// markers and other generated kinds keep their specialized algorithms.
	generated := !disable_absolute_pseudo_measurements && node.is_generated_for_pseudo_element()
		&& static_generated_measurement_input(node)
	if !generated {
		owner := node.dom_node() or { return false }
		element := owner.as_element() or { return false }
		if !element.is_html_element() { return false }
		if element.local_name() !in ['div', 'span', 'p', 'section', 'article', 'aside',
			'header', 'footer', 'nav', 'main', 'a', 'label'] { return false }
	}
	computed := node.computed_values()
	if computed.position_anchor() != none { return false }
	for property in [css.PropertyID.top, .right, .bottom, .left] {
		if value := unsafe { &css.ComputedProperties(computed) }.typed_property_value(property) {
			if value is css.AnchorStyleValue { return false }
			// A calc() of one absolute px length is that length; other
			// calculations can depend on state outside the measured subtree.
			if value is css.CalculatedStyleValue && (retain_calculated_absolute_measurement_insets
				|| value.absolute_px_length() == none) { return false }
		}
	}
	return true
}

fn measurement_absolute_dependencies_are_internal(root &Node, node &Node) bool {
	containing := node.containing_block() or { return false }
	static_containing := node.static_position_containing_block() or { return false }
	return root.is_inclusive_ancestor_of(unsafe { &Node(containing) })
		&& unsafe { &Node(containing) }.is_inclusive_ancestor_of(node)
		&& root.is_inclusive_ancestor_of(unsafe { &Node(static_containing) })
		&& unsafe { &Node(static_containing) }.is_inclusive_ancestor_of(node)
}

fn measurement_inputs_have_ordinary_absolute_descendants(inputs []RetainedInlineInput) bool {
	for input in inputs {
		if input.node.is_absolutely_positioned() && input.measurement_image == none { return true }
	}
	return false
}

// Called in the shared pool's retained allocation scope. A one-use context
// should not pay to retain all descendant values and glyphs.
fn (mut pool MeasurementUsedValuesChunkPool) admit_absolute_measurement(node u64) bool {
	if pool.absolute_measurement_seen_[node] { return true }
	pool.absolute_measurement_seen_[node] = true
	return false
}

fn report_absolute_measurement_reuse(inputs []RetainedInlineInput) {
	if absolute_pseudo_measurement_diagnostics && !absolute_pseudo_measurement_reported {
		for input in inputs {
			if input.node.is_generated_for_pseudo_element()
				&& measurement_absolute_descendant_is_reusable(input.node) {
				absolute_pseudo_measurement_reported = true
				eprintln('Vox absolute pseudo measurement: reused validated before/after geometry')
				break
			}
		}
	}
	if !absolute_measurement_diagnostics || absolute_measurement_reported { return }
	for input in inputs {
		if measurement_absolute_descendant_is_reusable(input.node) {
			absolute_measurement_reported = true
			eprintln('Vox absolute measurement: reused owned static positions before final absolute layout')
			return
		}
	}
}

fn report_absolute_root_measurement_reuse(inputs []RetainedInlineInput) {
	if !absolute_root_measurement_diagnostics || absolute_root_measurement_reported
		|| inputs.len == 0 || !inputs[0].node.is_absolutely_positioned() { return }
	absolute_root_measurement_reported = true
	eprintln('Vox absolute root measurement: reused inner geometry before outer positioning')
}
