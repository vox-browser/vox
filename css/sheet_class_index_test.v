module css

import dom

fn test_sheet_class_index_tracks_class_and_tree_changes_between_inserts() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut root := unsafe { &dom.Node(document) }
	mut parent := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html')!
	root.append_child(parent.as_node())!
	mut parent_node := parent.as_node()
	mut first := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	first.set_attribute_value('class', 'other target')
	parent_node.append_child(first.as_node())!
	mut set := InvalidationSet{}
	set.set_needs_invalidate_class('target')
	for _ in 0 .. 3 {
		assert !invalidate_sheet_class_candidates(root, set)
	}
	first.set_needs_style_update_internal(false)
	assert invalidate_sheet_class_candidates(root, set)
	assert first.needs_style_update()
	first.set_attribute_value('class', 'other')
	assert !invalidate_sheet_class_candidates(root, set)
	for _ in 0 .. 2 {
		assert !invalidate_sheet_class_candidates(root, set)
	}
	first.set_needs_style_update_internal(false)
	assert invalidate_sheet_class_candidates(root, set)
	assert !first.needs_style_update()
	mut second := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	second.set_attribute_value('class', 'target')
	parent_node.append_child(second.as_node())!
	assert !invalidate_sheet_class_candidates(root, set)
}
