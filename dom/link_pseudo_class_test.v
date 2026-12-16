module dom

fn test_link_candidates_respect_local_names_namespaces_and_live_href() ! {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	for ns in [namespace_html_uri, namespace_svg_uri, 'http://www.w3.org/1998/Math/MathML',
		'urn:other', ''] {
		for tag in ['a', 'area', 'A', 'AREA', 'div', 'link'] {
			mut element := document.create_element_ns(ns, tag)!
			assert !element.matches_link_pseudo_class()
			element.set_attribute_value('href', '')
			expected := (tag == 'a' && ns in [namespace_html_uri, namespace_svg_uri,
				'http://www.w3.org/1998/Math/MathML']) || (tag == 'area' && ns == namespace_html_uri)
			assert element.matches_link_pseudo_class() == expected, '${ns} ${tag}'
			assert !element.matches_visited_pseudo_class()
			element.remove_attribute('href')
			assert !element.matches_link_pseudo_class()
		}
	}
	mut anchor := document.create_element_ns(namespace_svg_uri, 'svg:a')!
	anchor.set_attribute_value('href', '#target')
	assert anchor.matches_link_pseudo_class()
}
