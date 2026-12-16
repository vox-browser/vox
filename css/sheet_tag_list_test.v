module css

import dom

fn test_sheet_tag_list_checks_all_features_before_marking_and_descends_dirty_parents() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut root := document.as_node()
	mut parent := document.create_element_ns('http://www.w3.org/1999/xhtml', 'html')!
	root.append_child(parent.as_node())!
	mut node := parent.as_node()
	mut child := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div')!
	node.append_child(child.as_node())!
	mut other := document.create_element_ns('http://www.w3.org/1999/xhtml', 'button')!
	node.append_child(other.as_node())!
	parent.set_needs_style_update_internal(true)
	child.set_needs_style_update_internal(false)
	other.set_needs_style_update_internal(false)
	mut set := InvalidationSet{}
	for name in ['html', 'span', 'p', 'section', 'a', 'h1', 'h2', 'div'] {
		set.set_needs_invalidate_tag_name(name)
	}
	mut mixed := InvalidationSet{}
	mixed.include_all_from(set)
	mixed.set_needs_invalidate_class('extra')
	assert !invalidate_sheet_tag_list(root, mixed)
	assert !child.needs_style_update()
	assert invalidate_sheet_tag_list(root, set) == !disable_sheet_tag_list
	assert child.needs_style_update() == !disable_sheet_tag_list
	assert !other.needs_style_update()
}
