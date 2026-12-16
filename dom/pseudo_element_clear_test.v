module dom

fn test_clearing_missing_pseudo_layout_nodes_keeps_ordinary_elements_compact() {
	document := Document.create(url_about_blank())
	mut element := document.create_element_ns(namespace_html_uri, 'div') or { panic(err) }
	assert element.rare_data_ == unsafe { nil }
	for pseudo in [PseudoElement.before, .after, .first_letter, .marker] {
		element.set_pseudo_element_node(int(pseudo), none)
		assert element.get_pseudo_element(int(pseudo)) == none
	}
	assert element.pseudo_element_record_count() == 0
	assert element.rare_data_ == unsafe { nil }
}

fn test_clearing_pseudo_layout_preserves_existing_computed_style_and_record_identity() {
	document := Document.create(url_about_blank())
	mut element := document.create_element_ns(namespace_html_uri, 'div') or { panic(err) }
	pseudo_type := int(PseudoElement.before)
	properties := &CSSComputedProperties_{}
	element.set_computed_properties(pseudo_type, properties)
	record := element.get_pseudo_element(pseudo_type) or { panic('missing styled pseudo') }
	element.set_pseudo_element_node(pseudo_type, &LayoutNodeWithStyle_{})
	assert element.get_pseudo_element_node(pseudo_type) != none
	element.set_pseudo_element_node(pseudo_type, none)
	assert element.get_pseudo_element_node(pseudo_type) == none
	assert element.pseudo_element_record_count() == 1
	assert voidptr(element.get_pseudo_element(pseudo_type) or { panic('lost pseudo') }) == voidptr(record)
	assert voidptr(element.computed_properties_for_pseudo(pseudo_type) or { panic('lost computed style') }) == voidptr(properties)
}

fn test_clearing_missing_pseudo_keeps_other_pseudo_layout_owners_unchanged() {
	document := Document.create(url_about_blank())
	mut element := document.create_element_ns(namespace_html_uri, 'div') or { panic(err) }
	before := int(PseudoElement.before)
	node := &LayoutNodeWithStyle_{}
	element.set_pseudo_element_node(before, node)
	element.set_pseudo_element_node(int(PseudoElement.first_letter), none)
	assert element.pseudo_element_record_count() == 1
	assert voidptr(element.get_pseudo_element_node(before) or { panic('lost layout owner') }) == voidptr(node)
	element.set_pseudo_element_node(before, none)
	assert element.get_pseudo_element_node(before) == none
	element.set_pseudo_element_node(before, node)
	assert voidptr(element.get_pseudo_element_node(before) or { panic('lost replacement owner') }) == voidptr(node)
}

fn test_first_letter_invalidation_finds_new_and_adopted_style_owners() {
	mut source := Document.create(URL{ value: 'https://source.example/' })
	mut destination := Document.create(URL{ value: 'https://destination.example/' })
	defer {
		destination.finalize()
		source.finalize()
	}
	mut owner := source.create_element('div')!
	child := source.create_element('span')!
	mut parent := owner.as_node()
	mut node := child.as_node()
	parent.append_child(node)!
	node.set_layout_node(&LayoutNode{})
	owner.set_computed_properties(int(PseudoElement.before), &CSSComputedProperties_{})
	assert !source.may_have_first_letter_
	assert node.first_letter_owner_for_layout_subtree_from(node) == none

	owner.set_computed_properties(int(PseudoElement.first_letter), &CSSComputedProperties_{})
	assert source.may_have_first_letter_
	found := node.first_letter_owner_for_layout_subtree_from(node) or { panic('missing owner') }
	assert voidptr(found) == voidptr(owner)
	assert !destination.may_have_first_letter_
	destination.adopt_node(parent)
	assert destination.may_have_first_letter_
	node.set_layout_node(&LayoutNode{})
	adopted := node.first_letter_owner_for_layout_subtree_from(node) or { panic('lost owner') }
	assert voidptr(adopted) == voidptr(owner)
	owner.set_computed_properties(int(PseudoElement.first_letter), none)
	assert node.first_letter_owner_for_layout_subtree_from(node) == none
}
