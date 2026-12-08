module dom

fn test_empty_referenced_description_suppresses_lower_priority_description() {
	mut document := Document.create(url_about_blank())
	mut root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'main') or { panic(err) }
	mut root_node := root.as_node()
	mut document_node := document.as_node()
	document_node.append_child(root_node) or { panic(err) }
	mut description := document.create_element_ns('http://www.w3.org/1999/xhtml', 'span') or { panic(err) }
	description.set_attribute_value('id', 'description')
	root_node.append_child(description.as_node()) or { panic(err) }
	mut button := document.create_element_ns('http://www.w3.org/1999/xhtml', 'button') or { panic(err) }
	root_node.append_child(button.as_node()) or { panic(err) }
	button.set_attribute_value('aria-description', ' lower  priority ')
	assert button.as_node().accessible_description(document)! == 'lower priority'
	button.set_attribute_value('aria-describedby', 'missing')
	assert button.as_node().accessible_description(document)! == 'lower priority'
	button.set_attribute_value('aria-describedby', 'missing description')
	assert button.as_node().accessible_description(document)! == ''
}
