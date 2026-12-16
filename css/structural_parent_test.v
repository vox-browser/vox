module css

import dom

fn match_structural_parent(text string, subject &dom.Element) bool {
	list := parse_selector_with_parser(text, {}) or { panic(text) }
	mut context := MatchContext{
		subject: unsafe { &dom.Element(subject) }
		collect_per_element_selector_involvement_metadata: true
	}
	return matches(list.selectors[0], subject, none, mut context, none, none, .normal, none)
}

fn test_non_subject_position_requires_a_matching_parent() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	mut root := document.create_element('main')!
	mut wrapper := document.create_element('div')!
	mut link := document.create_element('a')!
	mut doc := document.as_node()
	doc.append_child(root.as_node())!
	mut parent := root.as_node()
	parent.append_child(wrapper.as_node())!
	mut container := wrapper.as_node()
	container.append_child(link.as_node())!
	assert !match_structural_parent('.group > div:last-of-type a', link)
	assert !match_structural_parent('section > div:last-child a', link)
	assert !wrapper.affected_by_backward_structural_changes()
	root.set_attribute_value('class', 'group')
	assert match_structural_parent('.group > div:last-of-type a', link)
	assert wrapper.affected_by_backward_structural_changes()
	document.set_needs_full_style_update(false)
	parent.set_entire_subtree_needs_style_update(false)
	doc.set_entire_subtree_needs_style_update(false)
	container.set_entire_subtree_needs_style_update(false)
	sibling := document.create_element('div')!
	parent.append_child(sibling.as_node())!
	assert container.entire_subtree_needs_style_update()
	assert !match_structural_parent('.group > div:last-of-type a', link)
	document.set_quirks_mode(.yes)
	assert match_structural_parent('.GROUP > div:first-child a', link)
}

fn test_structural_dependency_activates_when_parent_gains_class() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	mut root := document.create_element('html')!
	mut wrapper := document.create_element('div')!
	mut link := document.create_element('a')!
	mut doc := document.as_node()
	doc.append_child(root.as_node())!
	mut parent := root.as_node()
	parent.append_child(wrapper.as_node())!
	mut container := wrapper.as_node()
	container.append_child(link.as_node())!
	add_document_author_style_sheet(document, 'a{color:blue}.group > div:last-of-type a{color:red}')
	css_style_computer_for(document)
	document.update_style()
	assert computed_value_for(link, .color)? == 'rgb(0, 0, 255)'
	root.set_attribute_value('class', 'group')
	document.update_style()
	assert computed_value_for(link, .color)? == 'rgb(255, 0, 0)'
	sibling := document.create_element('div')!
	parent.append_child(sibling.as_node())!
	document.update_style()
	assert computed_value_for(link, .color)? == 'rgb(0, 0, 255)'
}
