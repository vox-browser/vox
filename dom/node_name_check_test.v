module dom

fn test_single_name_interface_probes_preserve_namespace_case_and_node_type() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	anchor := document.create_element_ns(namespace_html_uri, 'a')!
	svg_anchor := document.create_element_ns(namespace_svg_uri, 'svg:a')!
	other := document.create_element_ns(namespace_html_uri, 'b')!
	upper := document.create_element_ns(namespace_svg_uri, 'A')!
	plain := document.create_element_ns(none, 'a')!
	assert anchor.as_node().is_html_anchor_element()
	assert !anchor.as_node().is_svg_a_element()
	assert svg_anchor.as_node().is_svg_a_element()
	assert !svg_anchor.as_node().is_html_anchor_element()
	assert !other.as_node().is_html_anchor_element()
	assert !upper.as_node().is_svg_a_element()
	assert !plain.as_node().is_html_anchor_element()
	assert plain.as_node().element_has_namespace_and_one_local_name('', 'a')
	assert !document.as_node().is_html_anchor_element()
	assert !anchor.as_node().is_html_input_element()
}
