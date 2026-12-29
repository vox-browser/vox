module layout

import html

fn test_absolute_grid_child_uses_final_content_height_after_ratio_growth() {
	for placement in ['auto / auto', '1 / auto'] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}#grid{display:grid;position:relative;width:800px;aspect-ratio:16/4}#item{position:absolute;top:0;left:0;height:100%;width:100%;grid-row:${placement}}</style><div id="grid"><div style="height:300px"></div><div id="item"></div></div>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 800, 600)
		grid := (document.get_element_by_id('grid') or { panic('grid') }).get_bounding_client_rect()
		item := (document.get_element_by_id('item') or { panic('item') }).get_bounding_client_rect()
		assert grid.height == 300, '${placement}: grid ${grid.height}'
		assert item.height == 300, '${placement}: child ${item.height}'
	}
}

fn test_column_flex_item_grid_sizes_tracks_to_flexed_height() {
	for basis in ['auto', '0%'] {
		mut document := html.parse_document('<!doctype html><style>body{margin:0}main{display:flex;flex-direction:column;min-height:300px}#grid{display:grid;flex:1 1 ${basis};align-items:center}</style><main><div id="grid"><div id="item" style="height:100px"></div></div></main>')
		defer { document.finalize() }
		_ = layout_document_typed_in_viewport(document, 800, 600)
		grid := (document.get_element_by_id('grid') or { panic('grid') }).get_bounding_client_rect()
		item := (document.get_element_by_id('item') or { panic('item') }).get_bounding_client_rect()
		assert grid.height == 300, '${basis}: grid ${grid.height}'
		assert item.y - grid.y == 100, '${basis}: offset ${item.y - grid.y}'
	}
}
