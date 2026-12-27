module main

import dom
import layout

// Raster tiling follows the root scrolling surface. Shadow and filter ink can
// extend beyond it without increasing the document's scrollable dimensions.
fn chromium_root_raster_extent(document &dom.Document) ?layout.LayoutRect {
	if document == unsafe { nil } { return none }
	result := layout.document_layout_result(document) or { return none }
	// The paint tree stores layout coordinates. Grid construction expects
	// CSS pixels and applies the capture scale separately.
	bounds := result.paint_tree.scrollable_overflow or { return none }
	scale := document.layout_coordinate_scale()
	if scale == 1 { return bounds }
	return layout.LayoutRect{
		x:      bounds.x / scale
		y:      bounds.y / scale
		width:  bounds.width / scale
		height: bounds.height / scale
	}
}
