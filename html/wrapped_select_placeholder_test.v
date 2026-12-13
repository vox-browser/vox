module html

import dom

fn test_wrapped_empty_option_is_a_placeholder_unless_inside_optgroup() {
	for wrapper_name in ['div', 'optgroup'] {
		mut document := dom.Document.create(dom.url_about_blank())
		mut select_element := document.create_element_ns(ns_html, 'select') or { panic(err) }
		select_element.set_attribute_value('required', '')
		wrapper := document.create_element_ns(ns_html, wrapper_name) or { panic(err) }
		mut option := document.create_element_ns(ns_html, 'option') or { panic(err) }
		option.set_attribute_value('value', '')
		mut select_node := select_element.as_node()
		select_node.append_child(wrapper.as_node()) or { panic(err) }
		mut wrapper_node := wrapper.as_node()
		wrapper_node.append_child(option.as_node()) or { panic(err) }
		select_control := unsafe { &dom.HTMLSelectElement(select_element) }
		html_select_element_update_selectedness(select_control)
		placeholder := html_select_element_placeholder_label_option(select_control)
		if wrapper_name == 'div' {
			assert voidptr(placeholder or { panic('missing wrapped placeholder') }) == voidptr(option)
			assert html_select_element_suffering_from_being_missing(select_control)
		} else {
			assert placeholder == none
			assert !html_select_element_suffering_from_being_missing(select_control)
		}
	}
}
