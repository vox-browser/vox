module page

import dom

// Platform editing dispatches beforeinput before changing the selected text.
// Scripted value setters and execCommand do not pass through this boundary.
pub fn dispatch_editing_beforeinput(document &dom.Document, input_type string, data ?string) bool {
	mut target_ranges := []&dom.StaticRange{}
	if document.active_input_events_target(none) != none {
		input_target := document.active_input_events_target(none) or { return true }
		if input_target.text_control_selection() == none {
			if selection := document.get_selection() {
				if range := selection.range() {
					target_ranges << dom.StaticRange.new(range.start_container(), range.start_offset(),
						range.end_container(), range.end_offset())
				}
			}
		}
	}
	target := document.focused_area() or {
		if body := document.body() { body.as_node() } else { unsafe { &dom.Node(document) } }
	}
	mut event := dom.InputEvent.create_from_platform_event('beforeinput', dom.InputEventInit{
		data: data
		input_type: input_type
	}, target_ranges, dom.current_event_timestamp())
	event.view_ = node_view(target)
	return dom.event_target_dispatch_event(unsafe { &dom.EventTarget(target) }, unsafe { &dom.Event(event) })
}

// The legacy TextEvent is still consumed by editors that feature-detect its
// interface. Dispatch it after beforeinput and honor cancellation before edits.
pub fn dispatch_editing_text_input(document &dom.Document, data string) bool {
	if !document.is_fully_active() { return false }
	target := document.focused_area() or { return true }
	if child_navigable := target.content_navigable() {
		if child_document := child_navigable.active_document() {
			if voidptr(child_document) != voidptr(document) {
				return dispatch_editing_text_input(child_document, data)
			}
		}
	}
	mut event := dom.TextEvent.create('textInput')
	event.init_text_event('textInput', true, true, node_view(target), data)
	event.composed_ = true
	event.is_trusted_ = true
	return dom.event_target_dispatch_event(unsafe { &dom.EventTarget(target) }, unsafe { &dom.Event(event) })
}
