module css

import dom

fn test_textarea_wrap_off_is_a_pre_presentational_hint() {
	mut document := dom.Document.create(dom.url_about_blank())
	mut textarea := document.create_element_ns('http://www.w3.org/1999/xhtml', 'textarea') or { panic(err) }
	for value in ['off', 'OFF', 'oFf'] {
		textarea.set_attribute_value('wrap', value)
		mut properties := CascadedProperties.new()
		apply_html_presentational_hints_to_cascade(mut properties, textarea)
		assert properties.property(.white_space_collapse)?.css_text == 'preserve'
		assert properties.property(.text_wrap_mode)?.css_text == 'nowrap'
	}
	for value in ['', 'soft', 'hard', ' off '] {
		textarea.set_attribute_value('wrap', value)
		mut properties := CascadedProperties.new()
		apply_html_presentational_hints_to_cascade(mut properties, textarea)
		assert properties.property(.white_space_collapse) == none
		assert properties.property(.text_wrap_mode) == none
	}
}
