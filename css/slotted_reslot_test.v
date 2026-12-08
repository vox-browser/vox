module css

import dom

fn test_slotted_rule_matching_observes_changes_to_the_assigned_slot() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut document_node := document.as_node()
	mut host := document.create_element_ns(dom.namespace_html_uri, 'div')!
	document_node.append_child(host.as_node())!
	mut leaf := document.create_element_ns(dom.namespace_html_uri, 'span')!
	leaf.set_attribute_value('class', 'target')
	mut host_node := host.as_node()
	host_node.append_child(leaf.as_node())!
	shadow := host.attach_shadow(dom.ShadowRootInit{mode: .open})!
	mut slot := document.create_element_ns(dom.namespace_html_uri, 'slot')!
	slot.set_attribute_value('name', 'named')
	mut shadow_node := unsafe { &dom.Node(shadow) }
	shadow_node.append_child(slot.as_node())!
	add_shadow_root_author_style_sheet(shadow, '::slotted(.target) { color: red }')

	computer := StyleComputer.new(document)
	subject := dom.AbstractElement.new(leaf, none)
	style_before := computer.compute_style(subject)
	assert leaf.as_node().assigned_slot_internal() == none
	assert style_before.property(.color, .no)?.css_text != 'rgb(255, 0, 0)'

	leaf.set_attribute_value('slot', 'named')
	style_assigned := computer.compute_style(subject)
	assert leaf.as_node().assigned_slot_internal() != none
	assert style_assigned.property(.color, .no)?.css_text == 'rgb(255, 0, 0)'

	slot.set_attribute_value('name', 'renamed')
	style_after := computer.compute_style(subject)
	assert leaf.as_node().assigned_slot_internal() == none
	assert style_after.property(.color, .no)?.css_text == style_before.property(.color, .no)?.css_text
}

fn test_slotted_rules_skip_intermediate_reslotted_slot_elements() {
	document := dom.Document.create(dom.url_about_blank())
	mut outer_host := document.create_element_ns('http://www.w3.org/1999/xhtml', 'outer-host') or {
		panic(err)
	}
	mut leaf := document.create_element_ns('http://www.w3.org/1999/xhtml', 'p') or {
		panic(err)
	}
	mut document_node := unsafe { &dom.Node(document) }
	document_node.append_child(outer_host.as_node()) or { panic(err) }
	mut outer_host_node := outer_host.as_node()
	outer_host_node.append_child(leaf.as_node()) or { panic(err) }

	outer_shadow := outer_host.attach_shadow(dom.ShadowRootInit{ mode: .open }) or { panic(err) }
	mut inner_host := document.create_element_ns('http://www.w3.org/1999/xhtml', 'inner-host') or {
		panic(err)
	}
	mut outer_slot := document.create_element_ns('http://www.w3.org/1999/xhtml', 'slot') or {
		panic(err)
	}
	mut outer_shadow_node := unsafe { &dom.Node(outer_shadow) }
	outer_shadow_node.append_child(inner_host.as_node()) or { panic(err) }
	mut inner_host_node := inner_host.as_node()
	inner_host_node.append_child(outer_slot.as_node()) or { panic(err) }

	inner_shadow := inner_host.attach_shadow(dom.ShadowRootInit{ mode: .open }) or { panic(err) }
	mut inner_slot := document.create_element_ns('http://www.w3.org/1999/xhtml', 'slot') or {
		panic(err)
	}
	mut inner_shadow_node := unsafe { &dom.Node(inner_shadow) }
	inner_shadow_node.append_child(inner_slot.as_node()) or { panic(err) }
	add_shadow_root_author_style_sheet(inner_shadow, '::slotted(*) { color: red }')

	assert leaf.as_node().assigned_slot_internal() != none
	assert outer_slot.as_node().assigned_slot_internal() != none
	assert outer_slot.as_node().root().is_shadow_root()
	computer := StyleComputer.new(document)
	slot_style := computer.compute_style(dom.AbstractElement.new(outer_slot, none))
	leaf_style := computer.compute_style(dom.AbstractElement.new(leaf, none))
	assert (slot_style.property(.color, .no) or { panic('slot color missing') }).css_text != 'rgb(255, 0, 0)'
	assert (leaf_style.property(.color, .no) or { panic('leaf color missing') }).css_text == 'rgb(255, 0, 0)'
}
