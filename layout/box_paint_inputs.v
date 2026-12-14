@[has_globals]
module layout

import css
import dom
import os

const retain_empty_paint_inputs = os.getenv('VOX_RETAIN_EMPTY_PAINT_INPUTS') == '1'
const empty_paint_inputs_diagnostics = os.getenv('VOX_EMPTY_PAINT_INPUTS_DIAGNOSTICS') == '1'

__global empty_paint_inputs_reported_document dom.UniqueNodeID

fn report_empty_paint_inputs(node &Node) {
	if !empty_paint_inputs_diagnostics { return }
	document := node.document()
	identity := document.as_node().unique_id()
	if empty_paint_inputs_reported_document != identity {
		empty_paint_inputs_reported_document = identity
		eprintln('Vox paint: skipped empty background layers and initial radii for ${document.url.serialize()}')
	}
}

// A computed background can be a list of several none layers. Inspect it
// once for both color resolution and the gradient and image paint paths.
fn box_paint_inputs(node &Node, computed &css.ComputedValues, color css.Color) (css.ColorResolutionContext, bool) {
	if retain_empty_paint_inputs {
		return paint_color_context_for_box(node, computed, color), true
	}
	mut needs_context := computed.filter().has_filters() || computed.backdrop_filter().has_filters()
	mut has_layers := false
	if image := computed.typed_property_value(.background_image) {
		has_layers = !computed_image_value_has_no_layers(image)
		if has_layers && paint_image_needs_color_context(image) { needs_context = true }
	}
	if needs_context { return color_resolution_context_for_typed_node(node, color), has_layers }
	return css.ColorResolutionContext{current_color: color}, has_layers
}
