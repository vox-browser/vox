module html

import dom

fn test_removing_form_resets_controls_left_in_old_tree_only() {
	mut document := parse_document('<main><form><input id=inside></form><input id=outside></main>')
	element := document.query_selector('form') or { panic('Missing form') }
	inside_element := document.query_selector('#inside') or { panic('Missing inside input') }
	outside_element := document.query_selector('#outside') or { panic('Missing outside input') }
	inside := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(inside_element) })
	mut outside := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(outside_element) })
	outside.control.set_form(unsafe { &dom.HTMLFormElement(element) })
	outside.control.set_parser_inserted()
	mut form_node := element.as_node()
	form_node.remove(false)
	assert outside.control.form() == none
	assert !outside.control.parser_inserted
	assert voidptr(inside.control.form() or { panic('Missing detached form owner') }) == voidptr(element)
}
