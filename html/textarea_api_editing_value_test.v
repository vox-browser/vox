module html

import dom

fn test_textarea_editing_node_uses_normalized_api_newlines() {
	mut document := parse_document('<textarea></textarea>')
	element := document.query_selector('textarea') or { panic('Missing textarea') }
	mut model := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(element) })
	model.create_shadow_tree_if_needed()
	model.set_value('a\r\nb\rc')
	text_node := model.text_node_ or { panic('Missing editor text') }
	assert model.raw_value_ == 'a\r\nb\rc'
	assert text_node.data() == 'a\nb\nc'
	model.text.set_range_text('X', 2, 3, .select)!
	assert model.value() == 'a\nX\nc' && text_node.data() == model.value()
	model.reset_algorithm()
	model.set_default_value('d\r\ne')
	assert model.raw_value_ == 'd\r\ne' && text_node.data() == 'd\ne'
	model.clear_algorithm()
	assert text_node.data() == ''
}
