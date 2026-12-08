module dom

fn test_accessible_slot_name_prefers_assigned_nodes_over_fallback() {
	mut document := Document.create(url_about_blank())
	slot_element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'slot') or { panic(err) }
	mut slot := unsafe { &HTMLSlotElement(slot_element) }
	mut fallback := document.create_element_ns('http://www.w3.org/1999/xhtml', 'span') or { panic(err) }
	fallback.set_attribute_value('aria-label', 'fallback')
	mut fallback_node := fallback.as_node()
	fallback_node.append_child(Text.new(document, 'fallback text').as_node()) or { panic(err) }
	mut slot_node := slot_element.as_node()
	slot_node.append_child(fallback_node) or { panic(err) }
	mut assigned := document.create_element_ns('http://www.w3.org/1999/xhtml', 'span') or { panic(err) }
	assigned.set_attribute_value('aria-label', 'assigned')
	slot.set_assigned_nodes([assigned.as_node()])
	mut visited := map[UniqueNodeID]bool{}
	assert slot_node.name_or_description(.name, document, mut visited, .yes, .yes)!.trim_space() == 'assigned'
	slot.set_assigned_nodes([]&Node{})
	visited.clear()
	assert slot_node.name_or_description(.name, document, mut visited, .yes, .yes)!.trim_space() == 'fallback'
}
