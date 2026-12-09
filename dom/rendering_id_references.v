module dom

import os

// Same-binary control for rendering_element_by_id: every id that enters,
// leaves or changes in the document lookup map rebuilds the layout tree again.
const rebuild_layout_for_every_id_change = os.getenv('VOX_REBUILD_LAYOUT_FOR_EVERY_ID_CHANGE') != ''

// Same-binary control: <use> lookups record their ids for
// rendering_element_by_id, so their id changes rebuild the layout tree again.
const record_svg_use_rendering_ids = os.getenv('VOX_RECORD_SVG_USE_RENDERING_IDS') != ''

// The lookup of a <use> element's target. Layout boxes come from the use's
// shadow tree, never from the target: the use element clones it again, or
// clears its clone, when the target changes (update_use_elements_that_reference_this,
// remove_from_use_element_that_reference_this), and the layout tree builder
// fills empty instances before style (materialize_svg_use_shadow_trees).
// Those shadow tree mutations flag their own layout tree updates, so the id is
// not recorded for a complete rebuild.
pub fn (d &Document) svg_use_element_by_id(id string) ?&Element {
	if record_svg_use_rendering_ids { return d.rendering_element_by_id(id) }
	return d.element_by_id(id)
}
