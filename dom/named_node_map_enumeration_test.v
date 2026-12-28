// Copyright (c) 2026-present, the Ladybird developers.
// SPDX-License-Identifier: BSD-2-Clause

module dom

// Ladybird a77aced1a001b62604dc39474fe658f06ad124c4.
fn test_named_node_map_enumeration_keeps_order_and_deduplicates_qualified_names() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut element := document.create_element('div')!
	for index in 0 .. 3000 {
		element.set_attribute_value('data-${index}', index.str())
	}
	element.set_attribute_ns_for_bindings(none, 'Uppercase', 'hidden')!
	element.set_attribute_ns_for_bindings('urn:a', 'duplicate', 'first')!
	element.set_attribute_ns_for_bindings('urn:b', 'duplicate', 'second')!
	attributes := element.attributes()
	names := attributes.supported_property_names()
	assert element.attribute_list_size() == 3003
	assert names.len == 3001
	for index in 0 .. 3000 {
		assert names[index] == 'data-${index}'
	}
	assert names.last() == 'duplicate'
	assert attributes.is_supported_property_name('data-1234')
	assert attributes.is_supported_property_name('duplicate')
	assert !attributes.is_supported_property_name('Uppercase')
	assert !attributes.is_supported_property_name('uppercase')
	assert !attributes.is_supported_property_name('missing')
	assert attributes.get_named_item('duplicate')?.value() == 'first'
}

fn test_named_node_map_uppercase_names_remain_supported_on_svg_and_xml_elements() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	mut svg := document.create_element_ns(namespace_svg_uri, 'svg')!
	svg.set_attribute_ns_for_bindings(none, 'viewBox', '0 0 10 10')!
	assert svg.attributes().supported_property_names() == ['viewBox']
	assert svg.attributes().is_supported_property_name('viewBox')
	assert !svg.attributes().is_supported_property_name('viewbox')
	document.set_document_type(.xml)
	mut element := document.create_element_ns(namespace_html_uri, 'div')!
	element.set_attribute_ns_for_bindings(none, 'Uppercase', 'kept')!
	assert element.attributes().supported_property_names() == ['Uppercase']
	assert element.attributes().is_supported_property_name('Uppercase')
}

fn test_attribute_lookup_folds_only_ascii_uppercase_in_html() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut element := document.create_element('div')!
	element.set_attribute_ns_for_bindings(none, 'Style', 'mixed')!
	element.set_attribute_ns_for_bindings(none, 'style', 'lower')!
	element.set_attribute_ns_for_bindings(none, 'data-Ä', 'accent')!
	assert element.get_attribute('style')? == 'lower'
	assert element.get_attribute('Style')? == 'lower'
	assert element.get_attribute('data-Ä')? == 'accent'
	assert !element.has_attribute('data-ä')
	mut svg := document.create_element_ns(namespace_svg_uri, 'svg')!
	svg.set_attribute_ns_for_bindings(none, 'viewBox', 'original')!
	assert svg.has_attribute('viewBox')
	assert !svg.has_attribute('viewbox')
	document.set_document_type(.xml)
	assert element.get_attribute('Style')? == 'mixed'
	assert element.get_attribute('style')? == 'lower'
}

fn test_attribute_length_filter_preserves_qualified_name_order_and_removal() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut element := document.create_element('div')!
	element.set_attribute_value('id', 'short')
	element.set_attribute_value('other', 'same length')
	element.set_attribute_ns_for_bindings('urn:first', 'x:key', 'first')!
	element.set_attribute_ns_for_bindings('urn:second', 'x:key', 'second')!
	assert element.get_attribute('MISSING') == none
	assert element.get_attribute('X:KEY')? == 'first'
	element.remove_attribute('X:KEY')
	assert element.get_attribute('x:key')? == 'second'
	element.remove_attribute('x:key')
	assert !element.has_attribute('X:KEY')
	assert element.get_attribute('other')? == 'same length'
	element.set_attribute_value('missing', 'added')
	assert element.get_attribute('MISSING')? == 'added'
}

fn test_attribute_lookup_normalizes_before_first_same_length_comparison() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut element := document.create_element('div')!
	element.set_attribute_value('id', 'short')
	element.set_attribute_ns_for_bindings(none, 'dAta', 'literal')!
	element.set_attribute_ns_for_bindings(none, 'data', 'folded')!
	assert element.get_attribute('dAta')? == 'folded'
	element.remove_attribute('dAta')
	assert !element.has_attribute('dAta')
	document.set_document_type(.xml)
	assert element.get_attribute('dAta')? == 'literal'
	assert !element.has_attribute('data')
}

fn test_qualified_name_filter_tracks_replacement_prefixes_and_collisions() {
	mut document := Document.create(url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut element := document.create_element('div')!
	element.set_attribute_value('data-one', 'first')
	element.set_attribute_value('data-two', 'second')
	assert qualified_name_bit('data-one') == qualified_name_bit('DATA-TWO')
	element.remove_attribute('data-one')
	assert !element.has_attribute('DATA-ONE')
	assert element.get_attribute('DATA-TWO')? == 'second'
	element.set_attribute_ns_for_bindings('urn:test', 'x:key', 'old')!
	mut donor := document.create_element('div')!
	donor.set_attribute_ns_for_bindings('urn:test', 'other:key', 'new')!
	replacement := donor.get_attribute_node_ns('urn:test', 'key')?
	donor.remove_attribute_ns('urn:test', 'key')
	element.set_attribute_node_ns_for_bindings(replacement)!
	assert !element.has_attribute('x:key')
	assert element.get_attribute('OTHER:KEY')? == 'new'
	assert element.get_attribute_node_ns('urn:test', 'key')?.prefix()? == 'other'
}
