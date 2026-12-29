module css

import dom

fn focusable_area_test_document() &dom.Document {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_browsing_context(&dom.BrowsingContext{})
	css_style_computer_for(document)
	return document
}

fn focusable_area_test_append(document &dom.Document, parent &dom.Node, local_name string, attributes map[string]string) &dom.Element {
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', local_name) or { panic(err) }
	for name, value in attributes {
		element.set_attribute_value(name, value)
	}
	mut mutable_parent := unsafe { &dom.Node(parent) }
	mutable_parent.append_child(element.as_node()) or { panic(err) }
	return element
}

fn test_elements_in_display_none_subtrees_are_not_focusable_areas() {
	document := focusable_area_test_document()
	html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
	body := focusable_area_test_append(document, html.as_node(), 'body', {})
	visible := focusable_area_test_append(document, body.as_node(), 'button', {})
	hidden := focusable_area_test_append(document, body.as_node(), 'div', {
		'style': 'display: none'
	})
	hidden_button := focusable_area_test_append(document, hidden.as_node(), 'button', {})
	tabbable := focusable_area_test_append(document, body.as_node(), 'span', {
		'tabindex': '0'
	})

	assert visible.is_focusable()
	assert !hidden_button.is_focusable()
	assert tabbable.is_focusable()
	assert !body.is_focusable()
}

fn test_frame_focusability_follows_navigable_container_rendering_requirements() {
	document := focusable_area_test_document()
	html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
	frameset := focusable_area_test_append(document, html.as_node(), 'frameset', {})
	visible := focusable_area_test_append(document, frameset.as_node(), 'frame', {})
	hidden := focusable_area_test_append(document, frameset.as_node(), 'frame', {
		'style': 'display: none'
	})
	assert visible.is_focusable()
	assert !hidden.is_focusable()
}

fn test_media_elements_are_focusable_areas_without_controls() {
	document := focusable_area_test_document()
	html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
	video := focusable_area_test_append(document, html.as_node(), 'video', {})
	assert video.is_focusable()
}

fn test_area_focusability_follows_its_rendered_associated_image() {
	document := focusable_area_test_document()
	html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
	body := focusable_area_test_append(document, html.as_node(), 'body', {})
	map_element := focusable_area_test_append(document, body.as_node(), 'map', {
		'name': 'shapes'
	})
	area := focusable_area_test_append(document, map_element.as_node(), 'area', {
		'href': '/target'
	})
	assert !area.is_focusable()

	mut image := focusable_area_test_append(document, body.as_node(), 'img', {
		'usemap': '#shapes'
	})
	assert area.is_focusable()

	image.set_attribute_value('style', 'display: none')
	assert !area.is_focusable()
}

fn test_content_visibility_hidden_skips_focusable_descendants_only_where_it_applies() {
	for display in ['block', 'flow-root', 'inline-block', 'flex', 'grid', 'table-cell'] {
		document := focusable_area_test_document()
		defer { document.finalize() }
		html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
		parent := focusable_area_test_append(document, html.as_node(), 'div', {
			'style': 'display:${display};content-visibility:hidden'
			'tabindex': '0'
		})
		child := focusable_area_test_append(document, parent.as_node(), 'button', {})
		assert parent.is_focusable(), display
		assert !child.is_focusable(), display
	}
	for display in ['inline', 'contents', 'table-row', 'table-row-group', 'ruby-base'] {
		document := focusable_area_test_document()
		defer { document.finalize() }
		html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
		parent := focusable_area_test_append(document, html.as_node(), 'div', {
			'style': 'display:${display};content-visibility:hidden'
		})
		child := focusable_area_test_append(document, parent.as_node(), 'button', {})
		assert child.is_focusable(), display
	}
}

fn test_content_visibility_focus_check_refreshes_style_and_crosses_shadow_roots() {
	document := focusable_area_test_document()
	defer { document.finalize() }
	html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
	mut host := focusable_area_test_append(document, html.as_node(), 'div', {
		'style': 'content-visibility:hidden'
	})
	shadow := host.attach_shadow(dom.ShadowRootInit{ mode: .open }) or { panic(err) }
	child := focusable_area_test_append(document, unsafe { &dom.Node(shadow) }, 'button', {})
	assert !child.is_focusable()
	host.set_attribute_value('style', 'content-visibility:visible')
	assert child.is_focusable()
	host.set_attribute_value('style', 'content-visibility:hidden')
	assert !child.is_focusable()
}

fn test_focusability_requires_visible_box_but_allows_visibility_override() {
	document := focusable_area_test_document()
	defer { document.finalize() }
	html := focusable_area_test_append(document, unsafe { &dom.Node(document) }, 'html', {})
	parent := focusable_area_test_append(document, html.as_node(), 'div', {
		'style': 'visibility:hidden'
	})
	hidden := focusable_area_test_append(document, parent.as_node(), 'button', {})
	visible := focusable_area_test_append(document, parent.as_node(), 'button', {
		'style': 'visibility:visible'
	})
	assert !hidden.is_focusable()
	assert visible.is_focusable()
}
