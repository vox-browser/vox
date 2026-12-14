module css

import dom

fn test_previous_property_pages_reuse_exact_immutable_inputs_and_keep_writes_private() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut computer := StyleComputer.new(document)
	red := parse_css_value(ParsingParams{}, 'red', .color)?
	blue := parse_css_value(ParsingParams{}, 'blue', .color)?
	index := (int(PropertyID.color) - int(first_longhand_property_id())) >> 4
	mut old := computed_properties_with_initial_values()
	old.set_property(.color, red, .no, .no)
	computer.publish_computed_property_pages(old)
	mut current := computed_properties_with_initial_values()
	current.set_property(.color, red, .no, .no)
	computer.publish_property_pages_with_previous(current, old.property_store_)
	assert voidptr(current.property_store_.pages[index]) == voidptr(old.property_store_.pages[index])
	current.set_property(.color, blue, .no, .no)
	assert old.property(.color, .no)?.css_text == 'red'
	computer.publish_property_pages_with_previous(current, old.property_store_)
	assert voidptr(current.property_store_.pages[index]) != voidptr(old.property_store_.pages[index])
	assert current.property(.color, .no)?.css_text == 'blue'

	old.set_property(.color, blue, .no, .no)
	mut next := computed_properties_with_initial_values()
	next.set_property(.color, blue, .no, .no)
	computer.publish_property_pages_with_previous(next, old.property_store_)
	assert voidptr(next.property_store_.pages[index]) != voidptr(old.property_store_.pages[index])
	old.set_property(.color, red, .no, .no)
	assert next.property(.color, .no)?.css_text == 'blue'
}

fn test_previous_property_pages_respect_document_ownership() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	mut allocations := document.enter_native_storage()
	mut computer := StyleComputer.new(document)
	computer.begin_computed_property_page_batch()
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	subject := dom.AbstractElement.new(element, none)
	old := computed_properties_with_initial_values()
	computer.prepare_computed_property_page_recycling(old)
	computer.publish_computed_property_pages(old)
	subject.set_computed_properties(computed_properties_to_dom(old))
	current := computed_properties_with_initial_values()
	$if prealloc {
		assert previous_property_store(subject, current) == unsafe { nil }
	}
	computer.prepare_computed_property_page_recycling(current)
	if !disable_previous_property_pages {
		assert voidptr(previous_property_store(subject, current)) == voidptr(old.property_store_)
	}
	computer.end_computed_property_page_batch()
	allocations.finish()
	document.finalize()
	document.release_native_storage()
}
