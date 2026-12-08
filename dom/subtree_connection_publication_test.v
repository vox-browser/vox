module dom

@[heap]
struct SubtreePublicationProbe {
	document &Document
	later &Element
mut:
	checking bool
	removing bool
	nested_inserted bool
	observed_connected bool
	observed_indexed bool
	post_connections int
}

fn observe_subtree_publication(target voidptr) {
	mut probe := unsafe { &SubtreePublicationProbe(target) }
	if !probe.checking { return }
	probe.observed_connected = probe.later.is_connected()
	probe.observed_indexed = probe.document.element_by_id_map().contains('later')
	if !probe.removing && !probe.nested_inserted {
		probe.nested_inserted = true
		script := probe.document.create_element_ns(namespace_html_uri, 'script') or { panic(err) }
		mut later_node := probe.later.as_node()
		later_node.append_child(script.as_node()) or { panic(err) }
	}
}

fn count_nested_script_connection(target voidptr, _ &Element) {
	mut probe := unsafe { &SubtreePublicationProbe(target) }
	probe.post_connections++
}

fn test_subtree_state_and_ids_are_published_before_steps_and_nested_scripts_connect_once() {
	mut document := Document.create(url_about_blank())
	mut root := document.create_element_ns(namespace_html_uri, 'main')!
	mut later := document.create_element_ns(namespace_html_uri, 'div')!
	root.set_attribute_value('id', 'first')
	later.set_attribute_value('id', 'later')
	mut root_node := root.as_node()
	root_node.append_child(later.as_node())!
	probe := &SubtreePublicationProbe{document: document, later: later, checking: true}
	document.add_form_associated_element_with_form_attribute(&FormAssociatedElement{
		target: probe
		element_with_id_added_or_removed_callback: observe_subtree_publication
	})
	document.set_lifecycle_hook(DocumentLifecycleHook{
		target: probe
		script_element_post_connection: count_nested_script_connection
	})
	mut document_node := document.as_node()
	document_node.append_child(root_node)!
	assert probe.observed_connected && probe.observed_indexed
	assert probe.post_connections == 1
	mut mutable_probe := unsafe { &SubtreePublicationProbe(probe) }
	mutable_probe.removing = true
	root_node.remove(false)
	assert !probe.observed_connected && !probe.observed_indexed
	assert !later.is_connected()
}

fn test_shadow_root_teardown_disconnects_descendants_before_removal_hooks() {
	mut document := Document.create(url_about_blank())
	mut host := document.create_element_ns(namespace_html_uri, 'div')!
	mut document_node := document.as_node()
	document_node.append_child(host.as_node())!
	shadow := host.attach_shadow(ShadowRootInit{mode: .open})!
	mut root := document.create_element_ns(namespace_html_uri, 'section')!
	child := document.create_element_ns(namespace_html_uri, 'span')!
	mut root_node := root.as_node()
	root_node.append_child(child.as_node())!
	mut shadow_node := shadow.as_node()
	shadow_node.append_child(root_node)!
	root_node.set_lifecycle_hook(NodeLifecycleHook{
		target: child
		removed_from: fn (target voidptr, _ NodeIsSubtreeRoot, _ ?&Node, _ &Node) {
			assert !unsafe { &Element(target) }.is_connected()
		}
	})
	host.set_shadow_root(none)
	assert !root.is_connected() && !child.is_connected()
}
