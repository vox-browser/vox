module layout

import dom
import html
import os

fn anchor_reuse_matches_full_rebuild(mut document dom.Document, label string) {
	before := (document.record_display_list() or { panic('paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	assert (document.record_display_list() or { panic('full paint') }).dump() == before, label
}

fn anchor_reuse_document() &dom.Document {
	mut rows := []string{}
	for index in 0 .. 20 {
		rows << '<p>unrelated row ${index}</p>'
	}
	// The anchored box precedes its anchor, and its containing block is the
	// initial containing block, so moving the anchor moves nothing else above.
	return html.parse_document('<!doctype html><style>body{margin:0;font:16px/20px sans-serif}#tips{height:40px}#tip{position:absolute;position-anchor:--a;top:anchor(bottom);left:anchor(right);width:30px;height:10px}#rows{display:flow-root}#anchor{anchor-name:--a;width:20px;height:20px;margin-left:50px}</style><body><div id="tips"><div id="tip"></div></div><div id="side"><div id="spacer" style="height:10px"></div><div id="anchor"></div></div><div id="rows">${rows.join('')}</div></body>')
}

// A pass that resolved an anchor reference keeps the clean subtrees that hold
// no anchored box: the unrelated rows are restored, while the anchored box's
// containing block is laid out again and follows the moved anchor.
fn test_anchor_positioning_blocks_only_subtrees_with_anchored_boxes() {
	mut document := anchor_reuse_document()
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 800, 600)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	mut tip := document.get_element_by_id('tip') or { panic('tip') }
	first := tip.get_bounding_client_rect()
	assert first.x == 70
	assert first.y == 70
	mut spacer := document.get_element_by_id('spacer') or { panic('spacer') }
	reused_before := incremental_layout_reused_subtrees
	spacer.set_attribute_value('style', 'height:35px')
	document.update_layout(.debugging)
	moved := tip.get_bounding_client_rect()
	assert moved.x == 70
	assert moved.y == 95, 'anchored box kept its committed position: ${moved.y}'
	if os.getenv('VOX_DISABLE_INCREMENTAL_LAYOUT') == '' && os.getenv('VOX_RETAIN_ANCHOR_REUSE_BLOCKING') == '' {
		assert incremental_layout_reused_subtrees > reused_before
	}
	anchor_reuse_matches_full_rebuild(mut document, 'anchor moved')
	// Moving it back after a pass with reuse still resolves the current anchor.
	spacer.set_attribute_value('style', 'height:5px')
	document.update_layout(.debugging)
	assert tip.get_bounding_client_rect().y == 65
	anchor_reuse_matches_full_rebuild(mut document, 'anchor moved back')
}

// An incremental pass lays out again only its relayout roots. The anchor
// moves inside a fixed-size root while the box anchored to it lies outside:
// the pass positions that box again against the anchor's new geometry.
fn test_incremental_relayout_repositions_boxes_anchored_into_a_root() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0;font:16px/20px sans-serif}#tips{height:40px}#tip{position:absolute;position-anchor:--a;top:anchor(bottom);left:anchor(right);width:30px;height:10px}#side{height:100px;display:flow-root}#anchor{anchor-name:--a;width:20px;height:20px;margin-left:50px}</style><body><div id="tips"><div id="tip"></div></div><div id="side"><div id="spacer" style="height:10px"></div><div id="anchor"></div></div><p>after</p></body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 800, 600)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	mut tip := document.get_element_by_id('tip') or { panic('tip') }
	assert tip.get_bounding_client_rect().y == 70
	mut spacer := document.get_element_by_id('spacer') or { panic('spacer') }
	passes_before := incremental_layout_pass_count()
	repositions_before := incremental_anchored_repositions
	spacer.set_attribute_value('style', 'height:35px')
	document.update_layout(.debugging)
	moved := tip.get_bounding_client_rect()
	assert moved.x == 70
	assert moved.y == 95, 'anchored box kept its committed position: ${moved.y}'
	if os.getenv('VOX_DISABLE_INCREMENTAL_LAYOUT') == ''
		&& os.getenv('VOX_RETAIN_ANCHOR_INCREMENTAL_REJECTION') == '' {
		assert incremental_layout_pass_count() > passes_before
		assert incremental_anchored_repositions > repositions_before
	}
	anchor_reuse_matches_full_rebuild(mut document, 'anchor moved inside a root')
	spacer.set_attribute_value('style', 'height:5px')
	document.update_layout(.debugging)
	assert tip.get_bounding_client_rect().y == 65
	anchor_reuse_matches_full_rebuild(mut document, 'anchor moved back inside a root')
}

// ChatGPT's composer: a fixed footer holds a button that is both the anchor
// of a fixed menu after the footer and the containing block of an absolute
// ::before. A change in the footer relays it incrementally, and the menu is
// positioned again. Its anchor lookup must not lay out the footer (a final
// relayout root) again: on ChatGPT that inner layout, after the pass had
// positioned the footer's absolute descendants, left two ::before boxes
// unpositioned.
fn test_incremental_anchor_lookup_keeps_final_positioned_ancestors() {
	mut document := html.parse_document('<!doctype html><style>body{margin:0;font:16px/20px sans-serif}#menu{position:fixed;position-anchor:--add;bottom:anchor(top);left:anchor(left);width:100px;height:50px;background:blue}footer{position:fixed;left:0;bottom:0;width:400px;height:100px}form{display:flex;align-items:center}button{position:relative;display:flex;width:44px;height:44px;padding:0;border:0;background:none;anchor-name:--add}.tall{height:60px;width:20px}button::before{content:"";position:absolute;inset:5px;background:red}</style><body><p>page</p><footer><form id="form"><button id="add"></button><div>prompt</div></form></footer><div id="menu"></div></body>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 800, 600)
	_ = layout_document_typed_in_viewport(document, 800, 600)
	_ = (document.record_display_list() or { panic('paint') }).dump()
	mut form := document.get_element_by_id('form') or { panic('form') }
	old := document.get_element_by_id('add') or { panic('add') }
	mut replacement := document.create_element('button') or { panic(err) }
	passes_before := incremental_layout_pass_count()
	ancestor_layouts_before := incremental_anchor_ancestor_layouts
	_ = form.as_node().pre_insert(replacement.as_node(), old.as_node()) or { panic(err) }
	form.as_node().remove_child(old.as_node()) or { panic(err) }
	mut tall := document.create_element('div') or { panic(err) }
	tall.set_attribute_value('class', 'tall')
	form.as_node().append_child(tall.as_node()) or { panic(err) }
	document.update_layout(.debugging)
	if os.getenv('VOX_DISABLE_INCREMENTAL_LAYOUT') == ''
		&& os.getenv('VOX_RETAIN_ANCHOR_INCREMENTAL_REJECTION') == '' {
		assert incremental_layout_pass_count() > passes_before
		if os.getenv('VOX_RETAIN_INCREMENTAL_ANCHOR_ANCESTOR_LAYOUT') == '' {
			assert incremental_anchor_ancestor_layouts == ancestor_layouts_before
		}
	}
	anchor_reuse_matches_full_rebuild(mut document, 'anchor button replaced')
}
