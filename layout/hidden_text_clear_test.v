module layout

import dom
import html
import os

fn test_hidden_text_clear_keeps_dom_effects_without_rebuilding_visible_layout() {
	mut document := html.parse_document('<!doctype html><p>Visible</p><div id="outer" style="display:none"><div id="inner">  </div></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	mut inner := document.get_element_by_id('inner')?.as_node()
	old := inner.first_child()?
	mut observer := dom.MutationObserver.construct_impl(none)!
	mut options := dom.MutationObserverOptions{ child_list: true }
	observer.observe(inner, mut options)!
	defer { observer.disconnect() }
	document.mutation_observer_microtask_queued = true
	generation := document.layout_pass_generation
	inner.set_text_content('')!
	assert inner.children.len == 0
	records := observer.take_records()
	assert records.len == 1
	assert voidptr(records[0].removed_nodes[0]) == voidptr(old)
	document.update_layout(.debugging)
	if os.getenv('VOX_RETAIN_HIDDEN_TEXT_CLEAR_LAYOUT') != '1' {
		assert document.layout_pass_generation == generation
	}
	mut outer := document.get_element_by_id('outer')?
	outer.set_attribute_value('style', 'display:block')
	document.update_layout(.debugging)
	assert inner.unsafe_layout_node() != none
	assert inner.as_element()?.get_bounding_client_rect().height == 0
}

fn test_hidden_text_clear_allows_empty_selector_to_reveal_element() {
	mut document := html.parse_document('<!doctype html><style>#target{display:none}#target:empty{display:block;height:31px}</style><div id="target">hidden</div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	target := document.get_element_by_id('target')?
	assert target.get_bounding_client_rect().height == 0
	target.as_node().set_text_content('')!
	document.update_layout(.debugging)
	assert target.get_bounding_client_rect().height == 31
}

fn test_visible_text_clear_through_display_contents_still_updates_geometry() {
	mut document := html.parse_document('<!doctype html><div id="outer"><span id="target" style="display:contents">text</span></div>')
	defer { document.finalize() }
	_ = layout_document_typed_in_viewport(document, 400, 300)
	outer := document.get_element_by_id('outer')?
	assert outer.get_bounding_client_rect().height > 0
	document.get_element_by_id('target')?.as_node().set_text_content('')!
	document.update_layout(.debugging)
	assert outer.get_bounding_client_rect().height == 0
}
