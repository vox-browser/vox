module layout

import dom
import html
import os

fn ordinal_marker_matches_full_rebuild(mut document dom.Document) string {
	before := (document.record_display_list() or { panic('missing paint') }).dump()
	document.set_needs_full_layout_tree_update(true)
	document.update_layout(.debugging)
	after := (document.record_display_list() or { panic('missing full paint') }).dump()
	assert after == before
	return after
}

fn ordinal_marker_document() &dom.Document {
	return html.parse_document('<!doctype html><style>
		body{margin:0;font:16px/20px sans-serif}
		section{display:flow-root}
		ol.roman{list-style-type:upper-roman}
		ol.tinted li::marker{color:#c00}
	</style><body><div id="changed"><p id="text">first</p></div>
		<section id="stable"><ol id="list"><li>one</li><li>two</li><li>three</li></ol>
		<ol class="roman"><li>alpha</li><li>beta</li></ol></section><p>tail</p></body>')
}

fn ordinal_marker_texts(document &dom.Document, id string) []string {
	list := document.get_element_by_id(id) or { panic(id) }
	list_node := list.as_node()
	mut texts := []string{}
	for child in list_node.children {
		mirror := child.unsafe_layout_node() or { continue }
		box := unsafe { &Node(mirror.real_layout_handle()) }
		item := box.as_list_item_box() or { continue }
		marker := item.marker() or { continue }
		text_child := marker.first_child() or { continue }
		text := text_child.as_text_node() or { continue }
		texts << text.text_for_rendering()
	}
	return texts
}

fn ordinal_marker_text(document &dom.Document) &dom.Node {
	paragraph := document.get_element_by_id('text') or { panic('text') }
	node := paragraph.as_node()
	return node.first_child() or { panic('text node') }
}

// Ordered list markers are built alike for every ordinal and get their text
// in layout. A clean subtree of ordered lists keeps its boxes across a tree
// rebuild and its committed layout across a change elsewhere, while an
// inserted item still renumbers the markers after it.
fn test_ordered_list_subtrees_are_reused_until_their_ordinals_change() {
	// Device layout keeps each box's style projected into layout coordinates.
	for scale in [1.0, 2.0] {
		ordered_list_reuse_case(scale)
	}
}

fn ordered_list_reuse_case(scale f64) {
	mut document := ordinal_marker_document()
	defer { document.finalize() }
	document.set_layout_coordinate_scale(scale)
	_ = layout_document_typed_in_viewport(document, 400, 300)
	reuses := os.getenv('VOX_RETAIN_ORDINAL_MARKER_BLOCKING') == ''
		&& (scale == 1 || os.getenv('VOX_RETAIN_MARKER_STYLE_IDENTITY') == '')
	section := document.get_element_by_id('stable') or { panic('section') }
	section_node := section.as_node()
	kept_mirror := section_node.unsafe_layout_node() or { panic('section box') }
	kept := kept_mirror.real_layout_handle()
	assert ordinal_marker_texts(document, 'list') == ['1. ', '2. ', '3. ']
	mut changed := document.get_element_by_id('changed') or { panic('changed') }
	for index in 0 .. 2 {
		reused_before := incremental_layout_reused_subtree_count()
		if index == 0 {
			// A layout tree update next to the lists.
			changed.set_inner_html('<p id="text">line<br>line</p>') or { panic(err) }
		} else {
			// A text change, laid out incrementally.
			mut text := ordinal_marker_text(document)
			text.set_node_value('x') or { panic(err) }
		}
		document.update_layout(.debugging)
		reused := incremental_layout_reused_subtree_count() - reused_before
		if reuses {
			assert reused >= 1, 'scale ${scale} pass ${index}'
			if index == 0 {
				mirror := section_node.unsafe_layout_node() or { panic('section box') }
				assert mirror.real_layout_handle() == kept
			}
		} else {
			assert reused == 0, 'scale ${scale} pass ${index}'
		}
		assert ordinal_marker_texts(document, 'list') == ['1. ', '2. ', '3. '], 'pass ${index}'
		ordinal_marker_matches_full_rebuild(mut document)
	}
	// A ::marker color change reaches the kept marker boxes.
	mut tinted := document.get_element_by_id('list') or { panic('list') }
	tinted.set_attribute_value('class', 'tinted')
	document.update_layout(.debugging)
	mut sibling := document.get_element_by_id('changed') or { panic('changed') }
	sibling.set_inner_html('<p id="text">tinted</p>') or { panic(err) }
	document.update_layout(.debugging)
	ordinal_marker_matches_full_rebuild(mut document)
	// A new first item renumbers the clean items after it.
	mut list := document.get_element_by_id('list') or { panic('list') }
	mut first := document.create_element('li') or { panic(err) }
	mut first_node := first.as_node()
	first_node.append_child(document.create_text_node('zero').as_node()) or { panic(err) }
	mut list_node := list.as_node()
	list_node.insert_before(first_node, list_node.first_child(), false)
	document.update_layout(.debugging)
	assert ordinal_marker_texts(document, 'list') == ['1. ', '2. ', '3. ', '4. ']
	ordinal_marker_matches_full_rebuild(mut document)
	assert ordinal_marker_texts(document, 'list') == ['1. ', '2. ', '3. ', '4. ']
}

fn test_box_changes_renumber_surviving_list_items_and_adoption_clears_cache() {
	mut document := html.parse_document('<!doctype html><ol id="list" reversed start="9"><li id="first" value="20">one</li><li id="next">two</li><li>three</li></ol>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	mut first := document.get_element_by_id('first') or { panic('first') }
	mut next := document.get_element_by_id('next') or { panic('next') }
	assert next.ordinal_value() == 19
	first.set_attribute_value('style', 'display:none')
	document.update_layout(.debugging)
	assert next.ordinal_value() == 9
	assert ordinal_marker_texts(document, 'list') == ['9. ', '8. ']
	ordinal_marker_matches_full_rebuild(mut document)
	first.set_attribute_value('style', 'display:list-item')
	document.update_layout(.debugging)
	assert next.ordinal_value() == 19
	mut destination := html.parse_document('<!doctype html><body></body>')
	defer { destination.finalize() }
	destination.adopt_node(next.as_node())
	assert next.ordinal_generation_ == 0
	assert next.ordinal_value() == 1
}
