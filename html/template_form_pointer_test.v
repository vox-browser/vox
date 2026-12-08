module html

import dom

fn test_template_fragment_ignores_the_outer_form_pointer() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	outer := document.create_element_ns(ns_html, 'form') or { panic(err) }
	context := document.create_element_ns(ns_html, 'template') or { panic(err) }
	mut outer_node := outer.as_node()
	outer_node.append_child(context.as_node()) or { panic(err) }
	nodes := parse_html_fragment(context, '<form><form><input></form></form>')
	assert nodes.len == 1
	first := nodes[0].as_element() or { panic('missing first form') }
	assert first.local_name() == 'form'
	children := first.as_node().children_as_vector()
	assert children.len == 1
	second := children[0].as_element() or { panic('missing nested form') }
	assert second.local_name() == 'form'
	assert second.as_node().children_as_vector().len == 1
}

fn test_template_table_allows_a_form_without_changing_the_form_pointer() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	context := document.create_element_ns(ns_html, 'template') or { panic(err) }
	nodes := parse_html_fragment(context, '<table><form></form></table><form></form>')
	assert nodes.len == 2
	assert (nodes[0].as_element() or { panic('table') }).local_name() == 'table'
	children := nodes[0].children_as_vector()
	assert children.len == 1
	assert (children[0].as_element() or { panic('form in table') }).local_name() == 'form'
	assert (nodes[1].as_element() or { panic('following form') }).local_name() == 'form'
}
