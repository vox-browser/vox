module dom

fn test_button_description_uses_title_only_when_its_own_name_did_not() {
	mut document := Document.create(url_about_blank())
	mut button := document.create_element_ns('http://www.w3.org/1999/xhtml', 'button')!
	button.set_attribute_value('title', '  details  ')
	assert button.as_node().accessible_name(document, .no)! == 'details'
	assert button.as_node().accessible_description(document)! == ''
	button.set_attribute_value('aria-label', 'details')
	assert button.as_node().accessible_description(document)! == 'details'
	button.remove_attribute('aria-label')
	mut child := document.create_element_ns('http://www.w3.org/1999/xhtml', 'span')!
	child.set_attribute_value('title', 'details')
	mut node := button.as_node()
	node.append_child(child.as_node())!
	assert node.accessible_name(document, .no)! == 'details'
	assert node.accessible_description(document)! == 'details'
	button.set_attribute_value('aria-description', '')
	assert node.accessible_description(document)! == ''
}
