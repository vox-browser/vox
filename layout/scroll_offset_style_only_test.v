module layout

import dom
import html

// scrollTop/scrollLeft of an element that is not a scroll container is zero
// once style is current; reading it after a mutation must not lay out.
fn test_non_scroll_container_offsets_skip_layout_and_scrollers_keep_it() {
	document := html.parse_document('<!doctype html><style>html,body{margin:0}#scroller{width:100px;height:50px;overflow:auto}#tall{height:300px}</style><div id="scroller"><div id="tall"></div></div><div id="plain">text</div><input id="field" value="a long value that scrolls">')
	_ := html.WindowModel.create_top_level(document, none, 'scroll-offset-style')!
	_ = layout_document_typed_in_viewport(document, 200, 100)
	mut scroller := document.get_element_by_id('scroller') or { panic('scroller') }
	mut plain := document.get_element_by_id('plain') or { panic('plain') }
	field := document.get_element_by_id('field') or { panic('field') }
	scroller.el_scroll(0, 40)
	assert scroller.scroll_top() == 40

	mut mutable_document := unsafe { &dom.Document(document) }
	plain.set_attribute_value('data-mutated', '1')
	mut text := document.create_element('span') or { panic(err) }
	mut plain_node := plain.as_node()
	plain_node.append_child(text.as_node()) or { panic(err) }
	assert !mutable_document.layout_is_up_to_date()
	assert plain.scroll_top() == 0
	assert plain.scroll_left() == 0
	// Style only: the mutation's layout is still pending.
	assert !mutable_document.layout_is_up_to_date()
	// A scroller's offset needs its box.
	assert scroller.scroll_top() == 40
	assert mutable_document.layout_is_up_to_date()

	// A style change that makes the element scroll takes the layout path.
	plain.set_attribute_value('style', 'overflow:auto;height:10px')
	assert plain.scroll_top() == 0
	assert mutable_document.layout_is_up_to_date()
	// Form controls scroll their text and keep the layout path.
	mut field_node := field.as_node()
	field_node.append_child(document.create_text_node('').as_node()) or {}
	_ = field.scroll_left()
	assert mutable_document.layout_is_up_to_date()
}
