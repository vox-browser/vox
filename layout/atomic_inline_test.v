module layout

import css
import dom

fn test_atomic_inline_agrees_with_general_containing_block_checks() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	text := TextNode.new(document, document.create_text_node('text').as_node(), 'text')
	assert !text.is_atomic_inline()
	assert !TextNode.new_generated(document, 'generated').is_atomic_inline()
	assert Node{ is_list_item_marker_box_: true }.is_atomic_inline()
	assert Node{ is_replaced_box_: true }.is_atomic_inline()
	plain := document.create_element_ns(none, 'input')!
	assert !Node{ dom_node_: plain.as_node() }.is_atomic_inline()
	input := document.create_element_ns(dom.namespace_html_uri, 'input')!
	assert Node{ dom_node_: input.as_node() }.is_atomic_inline()
	for display in ['inline', 'inline-block', 'inline-flex', 'inline-grid', 'block', 'flex', 'grid'] {
		mut element := document.create_element_ns(dom.namespace_html_uri, 'span')!
		element.set_attribute_value('style', 'display:${display}')
		style := css.css_style_computer_for(document).compute_style(dom.AbstractElement.new(element, none))
		mut block := BlockContainer.new(document, element.as_node(), style)
		inline_box := InlineNode.new(document, element.as_node(), style)
		for list_item in [false, true] {
			block.is_list_item_box_ = list_item
			for node in [unsafe { &Node(block) }, unsafe { &Node(inline_box) }] {
				resolved := node.display()
				expected := resolved.is_inline_outside()
					&& (!resolved.is_flow_inside() || node.forms_containing_block_for_children())
				assert node.is_atomic_inline() == expected, display
			}
		}
	}
}
