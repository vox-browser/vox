module dom

fn test_document_position_tracks_sibling_indices_and_diverging_branches() {
	mut doc := Document.create(url_about_blank())
	defer { doc.finalize() }
	mut root := doc.create_document_fragment().as_node()
	mut left := doc.create_element_ns(namespace_html_uri, 'div')!
	mut right := doc.create_element_ns(namespace_html_uri, 'div')!
	mut a := left.as_node()
	mut b := right.as_node()
	x := doc.create_text_node('x').as_node()
	y := doc.create_text_node('y').as_node()
	a.append_child(x)!
	b.append_child(y)!
	root.append_child(a)!
	for i in 0 .. 128 {
		root.append_child(doc.create_text_node(i.str()).as_node())!
	}
	root.append_child(b)!
	assert a.compare_document_position(b) == document_position_following
	assert b.compare_document_position(a) == document_position_preceding
	assert x.compare_document_position(y) == document_position_following
	assert y.compare_document_position(a) == document_position_preceding
	assert a.compare_document_position(a) == document_position_equal
	assert a.compare_document_position(x) == (document_position_contained_by | document_position_following)
	assert x.compare_document_position(a) == (document_position_contains | document_position_preceding)
	b.remove(false)
	assert a.compare_document_position(b) & document_position_disconnected != 0
	root.insert_before(b, a, false)
	assert a.compare_document_position(b) == document_position_preceding
	assert b.compare_document_position(a) == document_position_following
	assert x.compare_document_position(y) == document_position_preceding
	assert y.compare_document_position(x) == document_position_following
	left.set_attribute_value('title', 'left')
	right.set_attribute_value('title', 'right')
	left_record := left.get_attribute_node('title') or { panic('missing left attribute') }
	right_record := right.get_attribute_node('title') or { panic('missing right attribute') }
	l := Attr.from_attribute_record(left_record)
	r := Attr.from_attribute_record(right_record)
	assert l.as_node().compare_document_position(r.as_node()) == document_position_preceding
	assert l.as_node().compare_document_position(a) == (document_position_contains | document_position_preceding)
	assert a.compare_document_position(l.as_node()) == (document_position_contained_by | document_position_following)
}
