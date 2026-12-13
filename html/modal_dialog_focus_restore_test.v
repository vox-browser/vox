module html

import dom

fn test_modal_dialog_restores_previously_focused_element() {
	mut document := parse_document('<button id=before></button><dialog></dialog>')
	mut navigable := &dom.Navigable{active_document_: document, is_top_level_traversable_: true}
	navigable.traversable_navigable_ = navigable
	document.set_cached_navigable(navigable)
	before := document.query_selector('button') or { panic('Missing button') }
	element := document.query_selector('dialog') or { panic('Missing dialog') }
	dialog := unsafe { &dom.HTMLDialogElement(element) }
	document.set_focused_area(before.as_node())
	html_dialog_element_show_modal(dialog)!
	assert voidptr(dialog.previously_focused_element_ or { panic('Missing previous focus') }) == voidptr(before.as_node())
	html_dialog_element_close(dialog, none)
	assert voidptr(document.focused_area() or { panic('Missing restored focus') }) == voidptr(before.as_node())
	assert dialog.previously_focused_element_ == none
}
