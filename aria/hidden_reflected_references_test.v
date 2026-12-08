module aria

import dom

fn test_hidden_aria_targets_without_ids_are_referenced_by_reflected_lists() {
	mut document := dom.Document.create(dom.url_about_blank())
	root := document.create_element_ns('http://www.w3.org/1999/xhtml', 'main')!
	button := document.create_element_ns('http://www.w3.org/1999/xhtml', 'button')!
	mut label := document.create_element_ns('http://www.w3.org/1999/xhtml', 'span')!
	label.set_attribute_value('aria-hidden', 'true')
	mut label_node := label.as_node()
	label_node.append_child(dom.Text.new(document, 'hidden label').as_node())!
	mut root_node := root.as_node()
	root_node.append_child(button.as_node())!
	root_node.append_child(label_node)!
	mut document_node := document.as_node()
	document_node.append_child(root_node)!
	mut mixin := ARIAMixin.create(button, .button, none)
	assert !label.is_referenced()
	mixin.set_aria_labelled_by_elements([label])
	assert label.is_referenced()
	assert button.as_node().accessible_name(document, .no)! == 'hidden label'
	another_wrapper := ARIAMixin.create(button, .button, none)
	assert another_wrapper.aria_labelled_by_elements()?.len == 1
	mixin.set_aria_labelled_by_elements(none)
	assert !label.is_referenced()
	mixin.set_aria_described_by_elements([label])
	assert button.as_node().accessible_description(document)! == 'hidden label'
	mixin.set_aria_described_by_elements(none)
	assert !label.is_referenced()
}

fn test_svg_aria_references_count_when_the_target_is_hidden() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut root := document.create_element_ns('http://www.w3.org/2000/svg', 'svg')!
	mut label := document.create_element_ns('http://www.w3.org/2000/svg', 'text')!
	label.set_attribute_value('id', 'label')
	root.set_attribute_value('aria-labelledby', 'label')
	mut root_node := root.as_node()
	root_node.append_child(label.as_node())!
	assert label.is_referenced()
}
