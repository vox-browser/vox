module layout

import dom
import html
import os

fn detached_origins_match_full_rebuild(mut document dom.Document, label string) {
	before := (document.record_display_list() or { panic('paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	assert (document.record_display_list() or { panic('full paint') }).dump() == before, label
}

// A style change that also rebuilds an element's boxes first records the old
// box as an origin, then the in-place tree update detaches it and records its
// parent. The detached origin no longer stops the incremental pass, also when
// such changes outnumber the limit on separate changes.
fn test_rebuilt_boxes_do_not_stop_incremental_relayout() {
	mut spans := []string{}
	for index in 0 .. 80 {
		spans << '<span id="s${index}">item ${index}</span> '
	}
	mut document := html.parse_document('<!doctype html><style>body{margin:0;font:16px/20px sans-serif}#box{width:300px;height:400px;overflow:hidden;border:1px solid}#other{height:30px}</style><body><div id="box"><p id="line">${spans.join('')}</p></div><div id="other">other</div></body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 800, 600)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	retained := os.getenv('VOX_RETAIN_DETACHED_LAYOUT_ORIGINS') != ''
	enabled := os.getenv('VOX_DISABLE_INCREMENTAL_LAYOUT') == ''
	for step in ['one', 'many'] {
		count := if step == 'one' { 1 } else { 80 }
		before := incremental_layout_pass_count()
		for index in 0 .. count {
			mut span := document.get_element_by_id('s${index}') or { panic('s${index}') }
			span.set_attribute_value('style', if step == 'one' {
				'display:inline-block'
			} else {
				'display:inline-block;color:red'
			})
		}
		document.update_layout(.debugging)
		if enabled {
			if retained {
				assert incremental_layout_pass_count() == before, step
			} else {
				assert incremental_layout_pass_count() > before, step
			}
		}
		detached_origins_match_full_rebuild(mut document, step)
	}
}

fn test_child_list_can_relayout_its_unchanged_container() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0}#box{height:60px;overflow:hidden}p{margin:0}</style><body><div id="box"><p>first</p><p id="extra" style="display:none">second</p></div><div>tail</div></body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	_ = layout_document_typed_in_viewport(document, 400, 300)
	before := incremental_layout_pass_count()
	mut extra := document.get_element_by_id('extra') or { panic('extra') }
	extra.set_attribute_value('style', 'display:block')
	document.update_layout(.debugging)
	if allow_child_list_root && !disable_incremental_layout && !disable_in_place_tree_update {
		assert incremental_layout_pass_count() > before
	}
	detached_origins_match_full_rebuild(mut document, 'new child')
	// Changing the parent as well must invalidate its outer size.
	mut box := document.get_element_by_id('box') or { panic('box') }
	box.set_attribute_value('style', 'height:100px')
	extra.set_attribute_value('style', 'display:none')
	document.update_layout(.debugging)
	detached_origins_match_full_rebuild(mut document, 'parent height')
}

fn test_direct_layout_origin_wins_over_child_list_in_both_orders() {
	mut document := html.parse_document('<!doctype html><body></body>')
	defer { document.finalize() }
	node := Node.new(document, none)
	for direct_first in [true, false] {
		mut state := LayoutState.new()
		if direct_first { note_incremental_layout_origin(mut state, node, .direct) }
		note_incremental_layout_origin(mut state, node, .tree)
		note_incremental_layout_origin(mut state, node, .children)
		if !direct_first { note_incremental_layout_origin(mut state, node, .direct) }
		assert state.layout_invalidation_origins_.len == 1
		assert state.layout_invalidation_origins_[0].kind == .direct
	}
}
