module dom

import platform

fn test_collection_walk_matches_callback_adapter_in_tree_order_and_scope() {
	doc := Document.create(url_about_blank())
	mut root := doc.create_element('div')!
	mut parent := root.as_node()
	a := doc.create_element('span')!
	mut a_node := a.as_node()
	a_node.append_child(doc.create_element('b')!.as_node())!
	parent.append_child(a_node)!
	parent.append_child(doc.create_text_node('text').as_node())!
	parent.append_child(doc.create_element('i')!.as_node())!
	for scope in [CollectionScope.children, .descendants] {
		set_direct_collection_walk_for_testing(false)
		control := collect_elements_for_scope(parent, scope, fn (e &Element) bool { return true }, 0)
		set_direct_collection_walk_for_testing(true)
		candidate := collect_elements_for_scope(parent, scope, fn (e &Element) bool { return true }, 0)
		assert candidate.len == control.len
		for index, element in candidate { assert voidptr(element) == voidptr(control[index]) }
		assert candidate.len == if scope == .children { 2 } else { 3 }
	}
}

fn test_live_tag_collections_observe_insertions_and_preserve_qualified_names() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut root := document.create_element('main')!
	mut root_node := root.as_node()
	mut document_node := document.as_node()
	document_node.append_child(root_node)!
	mut branch := document.create_element('section')!.as_node()
	root_node.append_child(branch)!
	branch.append_child(document.create_element('span')!.as_node())!
	prefixed := document.create_element_ns('urn:sample', 'p:img')!
	branch.append_child(prefixed.as_node())!
	mut parent := unsafe { &ParentNode(root_node) }
	images := parent.get_elements_by_tag_name('IMG')
	assert images.item(0) == none
	unprefixed := document.create_element('img')!
	branch.append_child(unprefixed.as_node())!
	assert voidptr(images.item(0)?) == voidptr(unprefixed)
	assert images.length() == 1
	assert voidptr(parent.get_elements_by_tag_name('p:img').item(0)?) == voidptr(prefixed)
	branch.remove_child(unprefixed.as_node())!
	assert images.length() == 0
}

fn test_node_list_reads_keep_snapshots_independent_without_copying_on_each_read() {
	doc := Document.create(url_about_blank())
	mut parent := doc.create_element('div')!.as_node()
	first := doc.create_text_node('first').as_node()
	second := doc.create_element('span')!.as_node()
	parent.append_child(first)!
	parent.append_child(second)!
	live := parent.child_nodes()
	saved := StaticNodeList.create(parent.children_as_vector())
	filtered := LiveNodeList.create(parent, .children, fn (node &Node) bool { return node.is_element() })
	mut copy := live.collection()
	copy[0] = second
	assert voidptr(live.item(0)?) == voidptr(first)
	assert filtered.length() == 1 && voidptr(filtered.item(0)?) == voidptr(second)
	mut workspace := platform.new_arena('node list reads')
	entry := workspace.enter()
	before := workspace.usage().used
	for _ in 0 .. 64 {
		assert live.length() == 2 && saved.length() == 2
		assert voidptr(live.item(1)?) == voidptr(second)
		assert voidptr(saved.item(0)?) == voidptr(first)
	}
	after := workspace.usage().used
	workspace.leave(entry)
	workspace.release()
	$if prealloc { assert after == before }
	parent.remove_child(first)!
	assert live.length() == 1 && voidptr(live.item(0)?) == voidptr(second)
	assert saved.length() == 2 && voidptr(saved.item(0)?) == voidptr(first)
}
