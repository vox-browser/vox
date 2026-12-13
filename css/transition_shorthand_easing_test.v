module css

import dom

const transition_easing_ns = 'http://www.w3.org/1999/xhtml'

fn transition_easing_target(declarations string) &dom.Element {
	mut doc := dom.Document.create(dom.url_about_blank())
	doc.set_browsing_context(&dom.BrowsingContext{})
	mut html_el := doc.create_element_ns(transition_easing_ns, 'html') or { panic(err) }
	mut div := doc.create_element_ns(transition_easing_ns, 'div') or { panic(err) }
	mut doc_node := unsafe { &dom.Node(doc) }
	doc_node.append_child(html_el.as_node()) or { panic(err) }
	mut html_node := html_el.as_node()
	html_node.append_child(div.as_node()) or { panic(err) }
	add_document_author_style_sheet(doc, 'div { ${declarations} }')
	return div
}

fn transition_easing_value(element &dom.Element, property_id PropertyID) string {
	return computed_value_for(element, property_id) or { panic('no ${property_id}') }
}

fn test_transition_shorthand_takes_easing_keyword_as_timing_function() {
	div := transition_easing_target('transition: 0.15s ease-in')
	assert transition_easing_value(div, .transition_property) == 'all'
	assert transition_easing_value(div, .transition_timing_function) == 'ease-in'
	assert transition_easing_value(div, .transition_duration) == '0.15s'

	steps := transition_easing_target('transition: linear 1s, step-end 2s')
	assert transition_easing_value(steps, .transition_property) == 'all, all'
	assert transition_easing_value(steps, .transition_timing_function) == 'linear, steps(1)'
}

fn test_transition_shorthand_still_accepts_property_names() {
	div := transition_easing_target('transition: opacity 1s ease-out')
	assert transition_easing_value(div, .transition_property) == 'opacity'
	assert transition_easing_value(div, .transition_timing_function) == 'ease-out'
	// An identifier left after the easing slot is filled is still the property.
	both := transition_easing_target('transition: ease-in ease 1s')
	assert transition_easing_value(both, .transition_property) == 'ease'
	assert transition_easing_value(both, .transition_timing_function) == 'ease-in'
}

fn test_animation_shorthand_takes_easing_keyword_as_timing_function() {
	div := transition_easing_target('animation: 1s ease-in')
	assert transition_easing_value(div, .animation_name) == 'none'
	assert transition_easing_value(div, .animation_timing_function) == 'ease-in'

	named := transition_easing_target('animation: 1s ease-in slide')
	assert transition_easing_value(named, .animation_name) == 'slide'
	assert transition_easing_value(named, .animation_timing_function) == 'ease-in'
}
