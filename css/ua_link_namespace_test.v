module css

import dom

const ua_link_ns_html = 'http://www.w3.org/1999/xhtml'
const ua_link_ns_svg = 'http://www.w3.org/2000/svg'
const ua_link_ns_mathml = 'http://www.w3.org/1998/Math/MathML'

struct UALinkNamespaceFixture {
	html_anchor   &dom.Element
	svg_root      &dom.Element
	svg_anchor    &dom.Element
	mathml_anchor &dom.Element
}

// html > body > (a[href], svg > a[href], math > a[href])
fn ua_link_namespace_fixture() UALinkNamespaceFixture {
	mut doc := dom.Document.create(dom.url_about_blank())
	doc.set_browsing_context(&dom.BrowsingContext{})
	mut html_el := doc.create_element_ns(ua_link_ns_html, 'html') or { panic(err) }
	mut body := doc.create_element_ns(ua_link_ns_html, 'body') or { panic(err) }
	mut html_anchor := doc.create_element_ns(ua_link_ns_html, 'a') or { panic(err) }
	html_anchor.set_attribute_value('href', 'https://example.test/')
	mut svg_root := doc.create_element_ns(ua_link_ns_svg, 'svg') or { panic(err) }
	mut svg_anchor := doc.create_element_ns(ua_link_ns_svg, 'a') or { panic(err) }
	svg_anchor.set_attribute_value('href', 'https://example.test/')
	mut math := doc.create_element_ns(ua_link_ns_mathml, 'math') or { panic(err) }
	mut mathml_anchor := doc.create_element_ns(ua_link_ns_mathml, 'a') or { panic(err) }
	mathml_anchor.set_attribute_value('href', 'https://example.test/')

	mut doc_node := unsafe { &dom.Node(doc) }
	doc_node.append_child(html_el.as_node()) or { panic(err) }
	mut html_node := html_el.as_node()
	html_node.append_child(body.as_node()) or { panic(err) }
	mut body_node := body.as_node()
	body_node.append_child(html_anchor.as_node()) or { panic(err) }
	body_node.append_child(svg_root.as_node()) or { panic(err) }
	body_node.append_child(math.as_node()) or { panic(err) }
	mut svg_node := svg_root.as_node()
	svg_node.append_child(svg_anchor.as_node()) or { panic(err) }
	mut math_node := math.as_node()
	math_node.append_child(mathml_anchor.as_node()) or { panic(err) }
	return UALinkNamespaceFixture{
		html_anchor:   html_anchor
		svg_root:      svg_root
		svg_anchor:    svg_anchor
		mathml_anchor: mathml_anchor
	}
}

fn ua_link_namespace_value(element &dom.Element, property_id PropertyID) string {
	return computed_value_for(element, property_id) or { panic('no ${property_id}') }
}


// Regression guard: the html|* namespace prefix must still match HTML links.
fn test_html_link_keeps_ua_link_color_and_underline() {
	fixture := ua_link_namespace_fixture()
	assert element_matches_selector(fixture.html_anchor, ':link')
	assert ua_link_namespace_value(fixture.html_anchor, .text_decoration_line) == 'underline'
	assert ua_link_namespace_value(fixture.html_anchor, .cursor) == 'pointer'
	html_color := ua_link_namespace_value(fixture.html_anchor, .color)
	assert html_color != ua_link_namespace_value(fixture.svg_root, .color)
}

fn test_svg_link_does_not_receive_html_ua_link_styling() {
	fixture := ua_link_namespace_fixture()
	// The SVG anchor is still a link; only the HTML-scoped UA rules skip it.
	assert element_matches_selector(fixture.svg_anchor, ':link')
	assert ua_link_namespace_value(fixture.svg_anchor, .text_decoration_line) == 'none'
	assert ua_link_namespace_value(fixture.svg_anchor, .color) == ua_link_namespace_value(fixture.svg_root,
		.color)
	assert ua_link_namespace_value(fixture.svg_anchor, .color) != ua_link_namespace_value(fixture.html_anchor,
		.color)
	// The SVG UA sheet keeps its own pointer cursor for links.
	assert ua_link_namespace_value(fixture.svg_anchor, .cursor) == 'pointer'
}

fn test_mathml_link_keeps_link_color_without_underline() {
	fixture := ua_link_namespace_fixture()
	assert ua_link_namespace_value(fixture.mathml_anchor, .text_decoration_line) == 'none'
	assert ua_link_namespace_value(fixture.mathml_anchor, .color) == ua_link_namespace_value(fixture.html_anchor,
		.color)
	assert ua_link_namespace_value(fixture.mathml_anchor, .cursor) == 'pointer'
}
