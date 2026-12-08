module css

import dom

fn test_svg_use_dimensions_follow_mutation_and_restore_the_source_values() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/image.svg'})
	defer { document.finalize() }
	mut svg_root := document.create_element_ns('http://www.w3.org/2000/svg', 'svg')!
	mut root_node := document.as_node()
	root_node.append_child(svg_root.as_node())!
	mut svg_node := svg_root.as_node()
	mut symbol := document.create_element_ns('http://www.w3.org/2000/svg', 'symbol')!
	symbol.set_attribute_value('id', 'icon')
	symbol.set_attribute_value('width', '80')
	svg_node.append_child(symbol.as_node())!
	mut use_element := document.create_element_ns('http://www.w3.org/2000/svg', 'use')!
	use_element.set_attribute_value('href', '#icon')
	use_element.set_attribute_value('width', '40')
	use_element.set_attribute_value('height', '20')
	svg_node.append_child(use_element.as_node())!
	instance := use_element.shadow_root()?.as_node().first_child()?.as_element()?
	assert instance.get_attribute_value('width') == '40'
	assert instance.get_attribute_value('height') == '20'
	for valid in ['60', '30%', 'calc(10px + 20px)'] {
		use_element.set_attribute_value('width', valid)
		assert instance.get_attribute_value('width') == valid
	}
	for invalid in ['auto', '-1', 'not-a-length'] {
		use_element.set_attribute_value('width', invalid)
		assert instance.get_attribute_value('width') == '80'
	}
	use_element.set_attribute_value('width', '90')
	use_element.remove_attribute('width')
	assert instance.get_attribute_value('width') == '80'
	use_element.remove_attribute('height')
	assert !instance.has_attribute('height')
	assert voidptr(use_element.shadow_root()?.as_node().first_child()?.as_element()?) == voidptr(instance)
}
