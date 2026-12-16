module dom

fn test_layout_clear_visits_shadow_and_unslotted_children_of_clean_host() {
	document := Document.create(url_about_blank())
	ns := 'http://www.w3.org/1999/xhtml'
	mut host := document.create_element_ns(ns, 'div') or { panic(err) }
	mut root := host.as_node()
	shadow := host.attach_shadow(ShadowRootInit{ mode: .closed }) or { panic(err) }
	mut shadow_node := unsafe { &Node(shadow) }
	light := document.create_element_ns(ns, 'p') or { panic(err) }
	inner := document.create_element_ns(ns, 'span') or { panic(err) }
	root.append_child(light.as_node()) or { panic(err) }
	shadow_node.append_child(inner.as_node()) or { panic(err) }
	for child in [shadow_node, light.as_node(), inner.as_node()] {
		mut node := unsafe { &Node(child) }
		node.set_needs_layout_tree_update(true, .style_change)
		node.set_child_needs_layout_tree_update(true)
		node.set_needs_style_update_internal(true)
	}
	root.set_needs_layout_tree_update(false, .style_change)
	root.set_child_needs_layout_tree_update(false)
	root.clear_layout_tree_flags_in_subtree()
	for node in [shadow_node, light.as_node(), inner.as_node()] {
		assert !node.needs_layout_tree_update
		assert !node.child_needs_layout_tree_update
		assert node.layout_tree_update_reasons == 0
		assert node.needs_style_update()
	}
}
