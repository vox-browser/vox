module css

import dom

const table_section_valign_ns = 'http://www.w3.org/1999/xhtml'

fn test_table_section_valign_maps_to_vertical_align_hint() {
	mut doc := dom.Document.create(dom.url_about_blank())
	doc.set_browsing_context(&dom.BrowsingContext{})
	mut html_el := doc.create_element_ns(table_section_valign_ns, 'html') or { panic(err) }
	mut body := doc.create_element_ns(table_section_valign_ns, 'body') or { panic(err) }
	mut table := doc.create_element_ns(table_section_valign_ns, 'table') or { panic(err) }
	mut doc_node := unsafe { &dom.Node(doc) }
	doc_node.append_child(html_el.as_node()) or { panic(err) }
	mut html_node := html_el.as_node()
	html_node.append_child(body.as_node()) or { panic(err) }
	mut body_node := body.as_node()
	body_node.append_child(table.as_node()) or { panic(err) }
	mut table_node := table.as_node()

	mut sections := []&dom.Element{}
	mut cells := []&dom.Element{}
	for tag, valign in {
		'thead': 'top'
		'tbody': 'bottom'
		'tfoot': 'baseline'
	} {
		mut section := doc.create_element_ns(table_section_valign_ns, tag) or { panic(err) }
		section.set_attribute_value('valign', valign)
		mut row := doc.create_element_ns(table_section_valign_ns, 'tr') or { panic(err) }
		mut cell := doc.create_element_ns(table_section_valign_ns, 'td') or { panic(err) }
		mut row_node := row.as_node()
		row_node.append_child(cell.as_node()) or { panic(err) }
		mut section_node := section.as_node()
		section_node.append_child(row.as_node()) or { panic(err) }
		table_node.append_child(section.as_node()) or { panic(err) }
		sections << section
		cells << cell
	}
	mut plain := doc.create_element_ns(table_section_valign_ns, 'tbody') or { panic(err) }
	table_node.append_child(plain.as_node()) or { panic(err) }

	expected := ['top', 'bottom', 'baseline']
	for i, section in sections {
		assert computed_value_for(section, .vertical_align) or { panic('no vertical-align') } == expected[i], section.local_name()
		// The UA sheet's `tr, td, th { vertical-align: inherit }` carries the hint to cells.
		assert computed_value_for(cells[i], .vertical_align) or { panic('no cell vertical-align') } == expected[i], section.local_name()
	}
	// Without the attribute the UA `vertical-align: middle` still applies.
	assert computed_value_for(plain, .vertical_align) or { panic('no vertical-align') } == 'middle'
}

fn test_table_section_valign_is_a_presentational_hint_attribute() {
	doc := dom.Document.create(dom.url_about_blank())
	mut section_element := doc.create_element_ns(table_section_valign_ns, 'tbody') or {
		panic(err)
	}
	section_element.set_attribute_value('valign', 'top')
	section := unsafe { &dom.HTMLTableSectionElement(section_element) }
	assert html_table_section_element_is_presentational_hint(section, 'valign')
	mut properties := CascadedProperties.new()
	html_table_section_element_apply_presentational_hints(section, mut properties)
	assert properties.property(.vertical_align)?.css_text == 'top'
}
