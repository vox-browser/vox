module html

import dom

fn dataset_test_element() &dom.Element {
	document := parse_document('<div data-user-id="42" data-empty="" data--odd="x"></div>')
	document_element := document.document_element() or { panic('missing html') }
	body := document_element.as_node().children_as_vector()[1]
	return body.children_as_vector()[0].as_element() or { panic('missing div') }
}

fn test_dom_string_map_pairs_and_named_property() {
	element := dataset_test_element()
	dataset := DOMStringMap.create(element)
	assert dataset.supported_property_names() == ['userId', 'empty', 'Odd']
	assert dataset.determine_value_of_named_property('userId') == '42'
}

fn test_dom_string_map_lookup_matches_live_pairs_after_attribute_changes() {
	mut element := unsafe { &dom.Element(dataset_test_element()) }
	element.set_attribute_value('data-', 'empty name')
	element.set_attribute_value('data-café-au-lait', 'non-ASCII')
	element.set_attribute_value('data-letters--a9-', 'hyphens')
	element.set_attribute_value_ns('data-Ignored', 'uppercase', none, 'urn:foreign')
	element.set_attribute_value('data-duplicate', 'first')
	element.set_attribute_value_ns('data-duplicate', 'second', none, 'urn:foreign')
	mut dataset := DOMStringMap.create(element)
	for pair in dataset.get_name_value_pairs() {
		assert dataset.is_supported_property_name(pair.name)
		assert dataset.determine_value_of_named_property(pair.name) == pair.value
	}
	assert dataset.is_supported_property_name('letters-A9-')
	assert dataset.is_supported_property_name('caféAuLait')
	assert !dataset.is_supported_property_name('letters--a9-')
	assert !dataset.is_supported_property_name('user')
	assert !dataset.is_supported_property_name('userIdMore')
	assert !dataset.is_supported_property_name('UserId')
	assert !dataset.is_supported_property_name('Ignored')
	assert dataset.determine_value_of_named_property('') == 'empty name'
	assert dataset.determine_value_of_named_property('empty') == ''
	assert dataset.determine_value_of_named_property('duplicate') == 'first'
	dataset.delete_value('userId')
	assert !dataset.is_supported_property_name('userId')
	dataset.set_value_of_named_property('userId', 'new')!
	assert dataset.determine_value_of_named_property('userId') == 'new'
}

fn test_dom_string_map_set_and_delete() {
	element := dataset_test_element()
	mut dataset := DOMStringMap.create(element)
	dataset.set_value_of_new_named_property('accountName', dom.js_string('alice'))!
	assert element.get_attribute('data-account-name')? == 'alice'
	dataset.set_value_of_existing_named_property('accountName', dom.js_number(42))!
	assert dataset.named_item_value('accountName').string_data == '42.0'
	dataset.delete_value('accountName')
	assert element.get_attribute('data-account-name') == none

	if _ := dataset.set_value_of_named_property('bad-name', 'x') {
		assert false
	} else {
		assert err.msg().contains("'-' followed by a lowercase")
	}
}
