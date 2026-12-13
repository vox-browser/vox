module css

import dom

fn test_fallback_stylesheet_link_query_keeps_tree_order_and_local_names() {
	mut document := dom.Document.create(dom.URL{value: 'https://fallback-styles.test/page'})
	defer { document.finalize() }
	document.set_origin(document.url.origin())
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	mut document_node := document.as_node()
	document_node.append_child(root.as_node())!
	mut container := document.create_element_ns(dom.namespace_html_uri, 'div')!
	root.append_child(container)
	mut first := document.create_element_ns(dom.namespace_html_uri, 'link')!
	first.set_attribute_value('rel', 'stylesheet')
	first.set_attribute_value('href', '/sheet.css')
	style_url := 'https://fallback-styles.test/sheet.css'
	set_document_link_style_sheet_response(document, style_url, ImportedStyleSheetSource{
		css_text: 'div { color: red }'
		content_type: 'text/css'
		response_url: style_url
	})
	prefixed := document.create_element_ns('urn:fixture', 'example:link')!
	uppercase := document.create_element_ns('urn:fixture', 'LINK')!
	last := document.create_element_ns(dom.namespace_html_uri, 'link')!
	root.append_child(first)
	container.append_child(prefixed)
	container.append_child(uppercase)
	container.append_child(last)
	// The first link follows the existing container in tree order.
	for expected in [[prefixed, last, first], [prefixed, last]] {
		matches := fallback_stylesheet_link_candidates(document.as_node()).filter(it.local_name() == 'link')
		assert matches.len == expected.len
		for index, element in matches {
			assert voidptr(element) == voidptr(expected[index])
		}
		if expected.len == 3 {
			mut root_node := root.as_node()
			root_node.remove_child(first.as_node())!
		}
	}
	root.append_child(first)
	sync_document_style_elements(document)
	mut sheet := style_sheet_for_owner_node(document, first)?
	assert sheet.css_rules().length() == 1
	assert sheet.insert_rule('span { color: blue }', 1)! == 1
	first.set_attribute_value('media', 'print')
	sync_document_style_elements(document)
	assert voidptr(style_sheet_for_owner_node(document, first)?) == voidptr(sheet)
	assert !sheet.base.media.matches()
	assert sheet.css_rules().length() == 2
}
