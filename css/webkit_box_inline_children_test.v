module css

import dom

fn test_legacy_webkit_box_keeps_inline_children_inline() {
	for display in ['-webkit-box', '-webkit-inline-box', 'flex', 'inline-flex', 'grid'] {
		mut document := dom.Document.create(dom.url_about_blank())
		defer { document.finalize() }
		mut parent := document.create_element('div')!
		parent.set_attribute_value('style', 'display:${display}')
		child := document.create_element('span')!
		mut parent_node := parent.as_node()
		parent_node.append_child(child.as_node())!
		computer := StyleComputer.new(document)
		mut abstract_parent := dom.AbstractElement.new(parent, none)
		parent_style := computer.compute_style(abstract_parent)
		abstract_parent.set_computed_properties(computed_properties_to_dom(parent_style))
		child_style := computer.compute_style(dom.AbstractElement.new(child, none))
		assert child_style.display().is_inline_outside() == display.starts_with('-webkit-'), display
	}
}
