module html

import dom

fn test_form_owner_stops_at_first_matching_html_element_in_tree_order() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html')!
	mut blocker := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	mut form := document.create_element_ns('http://www.w3.org/1999/xhtml', 'form')!
	mut input := document.create_element_ns('http://www.w3.org/1999/xhtml', 'input')!
	blocker.set_attribute_value('id', 'owner')
	form.set_attribute_value('id', 'owner')
	input.set_attribute_value('form', 'owner')
	root.append_child(blocker)
	root.append_child(form)
	root.append_child(input)
	document.append_child(root)
	mut control := FormAssociatedElement.create(input)
	control.reset_form_owner()
	assert control.form() == none
	blocker.set_attribute_value('id', 'different')
	assert voidptr(control.form() or { panic('form owner') }) == voidptr(form)
	blocker.set_attribute_value('id', 'owner')
	assert control.form() == none
	root.as_node().remove_child(blocker.as_node())!
	assert voidptr(control.form() or { panic('form owner after removal') }) == voidptr(form)
}

fn test_form_owner_stops_at_svg_ids_and_ignores_empty_ids() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html')!
	mut svg := document.create_element_ns('http://www.w3.org/2000/svg', 'svg')!
	mut form := document.create_element_ns('http://www.w3.org/1999/xhtml', 'form')!
	mut input := document.create_element_ns('http://www.w3.org/1999/xhtml', 'input')!
	svg.set_attribute_value('id', 'owner')
	form.set_attribute_value('id', 'owner')
	input.set_attribute_value('form', 'owner')
	root.append_child(svg)
	root.append_child(form)
	root.append_child(input)
	document.append_child(root)
	mut control := FormAssociatedElement.create(input)
	control.reset_form_owner()
	assert control.form() == none
	svg.set_attribute_value('id', 'other')
	control.reset_form_owner()
	assert voidptr(control.form() or { panic('HTML form owner') }) == voidptr(form)
	form.set_attribute_value('id', '')
	input.set_attribute_value('form', '')
	control.reset_form_owner()
	// Both ports keep an empty ID attribute out of Element::id().
	assert control.form() == none
	assert form_element_find_form_by_id(document.as_node(), '') == none
}

fn test_form_owner_reset_preserves_past_names_when_explicit_owner_does_not_change() {
	mut document := parse_document('<form id=f></form><input form=f name=before>')
	form_element := document.query_selector('form') or { panic('Missing form') }
	input_element := document.query_selector('input') or { panic('Missing input') }
	mut form := HTMLFormElementModel.create(unsafe { &dom.HTMLFormElement(form_element) })
	form.named_item_value('before')
	mut input := unsafe { &dom.Element(input_element) }
	input.set_attribute_value('name', 'after')
	mut model := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(input_element) })
	model.control.reset_form_owner()
	assert form.is_supported_property_name('before')
	remembered := form.named_item_value('before')
	assert remembered is HTMLFormControlsCollectionElement
	assert voidptr((remembered as HTMLFormControlsCollectionElement).element) == voidptr(input_element)
}
