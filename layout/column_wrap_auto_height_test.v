module layout

import html

fn test_column_wrap_clamps_auto_height_before_collection_and_after_wrapping() {
	for minimum in [0, 100] {
		mut document := html.parse_document('<!doctype html><style>
			#flex { display:flex; flex-flow:column wrap; width:200px; box-sizing:border-box;
				padding:3px; border:2px solid; min-height:${minimum}px; max-height:80px }
			#flex > div { flex:none; width:30px; height:30px }
		</style><div id="flex"><div></div><div></div><div id="third"></div><div id="last"></div></div>')
		_ = layout_document_typed_in_viewport(document, 800, 600)
		flex := (document.get_element_by_id('flex') or { panic('flex') }).get_bounding_client_rect()
		third := (document.get_element_by_id('third') or { panic('third') }).get_bounding_client_rect()
		last := (document.get_element_by_id('last') or { panic('last') }).get_bounding_client_rect()
		if minimum == 0 {
			assert flex.height == 70
			assert third.y - flex.y == 5
			assert last.y - flex.y == 35
		} else {
			assert flex.height == 100
			assert third.y - flex.y == 65
			assert last.y - flex.y == 5
		}
		document.finalize()
	}
}
