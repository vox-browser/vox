module html

import dom

fn fullscreen_popover_test_document() &dom.Document {
	mut document := parse_document('<div popover=manual></div>')
	mut navigable := &dom.Navigable{active_document_: document, is_top_level_traversable_: true}
	navigable.traversable_navigable_ = navigable
	document.set_cached_navigable(navigable)
	install_document_fullscreen_hook(document)
	return document
}

fn test_fullscreen_target_stops_being_a_popover_and_cannot_be_shown() {
	mut document := fullscreen_popover_test_document()
	mut element := document.query_selector('div') or { panic('Missing popover') }
	popover := unsafe { &dom.HTMLElement(element) }
	html_element_show_popover(popover, .yes, none)!
	document.fullscreen_element_within_doc(mut element)
	assert popover.popover_visibility_state() == .hidden
	if _ := html_element_show_popover(popover, .yes, none) { assert false }
	else { assert err.msg().starts_with('InvalidStateError:') }
}

fn test_popover_showing_flag_clears_after_reentrant_fullscreen_error() {
	document := fullscreen_popover_test_document()
	element := document.query_selector('div') or { panic('Missing popover') }
	popover := unsafe { &dom.HTMLElement(element) }
	callback := &dom.CallbackType{
		handle_event: fn [element] (_ &dom.Event, _ ?&dom.EventTarget) dom.JSValue {
			mut target := unsafe { &dom.Element(element) }
			target.set_fullscreen_flag(true)
			return dom.js_undefined()
		}
	}
	unsafe { &dom.EventTarget(element.as_node()) }.set_event_handler_attribute('beforetoggle', callback)
	if _ := html_element_show_popover(popover, .yes, none) { assert false }
	else { assert err.msg().starts_with('InvalidStateError:') }
	assert !popover.popover_showing_or_hiding()
	assert popover.popover_visibility_state() == .hidden
}
