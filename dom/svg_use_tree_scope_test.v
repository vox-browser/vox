module dom

fn scoped_use_element(mut document Document, name string) &Element {
	return document.create_element_ns(namespace_svg_uri, name) or { panic('${err}') }
}

fn scoped_use_instance(element &Element) ?&Element {
	return element.shadow_root()?.as_node().first_child()?.as_element()
}

fn test_use_resolves_shadow_local_ids_and_refreshes_when_its_tree_changes() {
	mut document := Document.create(URL{value: 'https://example.test/image.svg'})
	defer { document.finalize() }
	document.completely_loaded_time = true
	mut root := scoped_use_element(mut document, 'svg')
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	mut outside := scoped_use_element(mut document, 'rect')
	outside.set_attribute_value('id', 'shape')
	outside.set_attribute_value('data-owner', 'outside')
	root_node.append_child(outside.as_node())!
	mut use_element := scoped_use_element(mut document, 'use')
	use_element.set_attribute_value('href', '#shape')
	for name in ['first', 'second'] {
		mut host := document.create_element_ns(namespace_html_uri, 'div')!
		root_node.append_child(host.as_node())!
		shadow := host.attach_shadow(ShadowRootInit{mode: .open})!
		mut shadow_node := shadow.as_node()
		mut local := scoped_use_element(mut document, 'rect')
		local.set_attribute_value('id', 'shape')
		local.set_attribute_value('data-owner', name)
		shadow_node.append_child(local.as_node())!
		shadow_node.append_child(use_element.as_node())!
		assert scoped_use_instance(use_element)?.get_attribute_value('data-owner') == name
	}
	root_node.append_child(use_element.as_node())!
	assert scoped_use_instance(use_element)?.get_attribute_value('data-owner') == 'outside'
}

fn test_use_in_shadow_tree_does_not_fall_back_to_an_outside_duplicate_id() {
	mut document := Document.create(URL{value: 'https://example.test/image.svg'})
	defer { document.finalize() }
	mut root := scoped_use_element(mut document, 'svg')
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	mut outside := scoped_use_element(mut document, 'rect')
	outside.set_attribute_value('id', 'shape')
	root_node.append_child(outside.as_node())!
	mut host := document.create_element_ns(namespace_html_uri, 'div')!
	root_node.append_child(host.as_node())!
	shadow := host.attach_shadow(ShadowRootInit{mode: .open})!
	mut shadow_node := shadow.as_node()
	mut use_element := scoped_use_element(mut document, 'use')
	use_element.set_attribute_value('href', '#shape')
	shadow_node.append_child(use_element.as_node())!
	assert scoped_use_instance(use_element) == none
}
