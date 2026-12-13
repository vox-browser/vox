module layout

import dom
import html
import os

fn svg_use_handle(document &dom.Document, id string) voidptr {
	element := document.get_element_by_id(id) or { panic(id) }
	mirror := element.as_node().unsafe_layout_node() or { panic('no box for ${id}') }
	return mirror.real_layout_handle()
}

fn svg_use_matches_full_rebuild(mut document dom.Document, label string) string {
	before := (document.record_display_list() or { panic('paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	assert (document.record_display_list() or { panic('full paint') }).dump() == before, label
	return before
}

// Icons drawn by <use> references to sprite symbols: changes of the use or of
// the symbols it references rebuild the icon's SVG viewport in its parent's
// list, keep the rest of the committed tree, and need no complete rebuild for
// the symbol ids.
fn test_svg_use_icons_update_in_place() {
	mut document := html.parse_document('<!doctype html><style>
		body{margin:0;font:16px/20px sans-serif}
		.box{height:20px;background:#eee}
		svg.sprite{position:absolute;width:0;height:0}
	</style><body>
		<svg class="sprite"><symbol id="square" viewBox="0 0 16 16"><path d="M0 0h16v16H0z" fill="green"/></symbol><symbol id="disc" viewBox="0 0 16 16"><circle cx="8" cy="8" r="8" fill="blue"/></symbol></svg>
		<div id="app">
			<div id="a" class="box">a</div>
			<div id="holder"><svg id="icon" width="16" height="16"><use id="instance" href="#square"/></svg></div>
		</div>
		<p id="tail">tail</p>
	</body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	enabled := os.getenv('VOX_DISABLE_IN_PLACE_TREE_UPDATE') == ''
		&& os.getenv('VOX_DISABLE_IN_PLACE_SVG_USE') == ''
	records_use_ids := os.getenv('VOX_RECORD_SVG_USE_RENDERING_IDS') != ''
	mut previous := svg_use_matches_full_rebuild(mut document, 'initial')
	for step in ['retarget', 'insert-icon', 'remove-symbol', 'restore-symbol'] {
		kept_app := svg_use_handle(document, 'app')
		kept_tail := svg_use_handle(document, 'tail')
		updated_before, _ := in_place_tree_update_statistics()
		match step {
			'retarget' {
				mut instance := document.get_element_by_id('instance') or { panic('instance') }
				instance.set_attribute_value('href', '#disc')
			}
			'insert-icon' {
				mut app := document.get_element_by_id('app') or { panic('app') }
				mut holder := document.create_element('div') or { panic(err) }
				holder.set_inner_html('<svg width="16" height="16"><use href="#square"/></svg>') or { panic(err) }
				mut app_node := app.as_node()
				app_node.append_child(holder.as_node()) or { panic(err) }
			}
			'remove-symbol' {
				mut disc := document.get_element_by_id('disc') or { panic('disc') }
				disc.as_node().remove(false)
			}
			else {
				mut square := document.get_element_by_id('square') or { panic('square') }
				mut sprite := square.as_node().parent() or { panic('sprite') }
				mut holder := document.create_element('div') or { panic(err) }
				holder.set_inner_html('<svg><symbol id="disc" viewBox="0 0 16 16"><rect width="8" height="8" fill="red"/></symbol></svg>') or { panic(err) }
				mut wrapper := holder.as_node().first_child() or { panic('wrapper') }
				mut symbol := wrapper.first_child() or { panic('symbol') }
				sprite.append_child(symbol) or { panic(err) }
			}
		}
		if !records_use_ids {
			assert !document.needs_full_layout_tree_update(), step
		}
		document.update_layout(.debugging)
		updated_after, _ := in_place_tree_update_statistics()
		if enabled && !records_use_ids {
			assert updated_after == updated_before + 1, step
			assert svg_use_handle(document, 'app') == kept_app, step
			assert svg_use_handle(document, 'tail') == kept_tail, step
		}
		painted := svg_use_matches_full_rebuild(mut document, step)
		assert painted != previous, step
		previous = painted
	}
}
