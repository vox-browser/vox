module css

import dom

fn test_simple_selector_names_survive_reuse_of_the_prelude_buffer() {
	for source in ['Article', '.Item', '#Main', 'Article#Main.Item > .Child'] {
		mut buffer := [64]u8{}
		for i, byte in source { buffer[i] = byte }
		input := unsafe { (&buffer[0]).vstring_with_len(source.len) }
		selector := simple_owned_selector(input) or { panic(source) }
		for i in 0 .. source.len { buffer[i] = `x` }
		assert selector.text() == source
		assert selector.serialize() == selector_from_text_impl(source).serialize()
		for compound in selector.compound_selectors() {
			for simple in compound.simple_selectors {
				name := if simple.type_ == .tag_name { simple.qualified_name().name } else { simple.name() }
				assert name.name.len > 0 && source.contains(name.name)
				assert name.lowercase_name == name.name.to_lower()
			}
		}
	}
}

fn test_simple_selector_constructor_matches_full_parser_metadata_and_matching() {
	document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut element := document.create_element('section')!
	element.set_attribute_value('id', 'Main')
	element.set_attribute_value('class', 'card selected -token _item --custom')
	for source in ['section', '.card', '#Main', 'section.card.selected#Main',
		'.-token._item.--custom', ' SECTION.card ', '.missing', 'article.card'] {
		actual := simple_owned_selector(source) or { panic(source) }
		expected := selector_from_text_impl(source)
		assert actual.text() == expected.text()
		assert actual.serialize() == expected.serialize()
		assert actual.specificity() == expected.specificity()
		assert actual.can_use_fast_matches() == expected.can_use_fast_matches()
		assert actual.data_.contained_pseudo_classes == expected.data_.contained_pseudo_classes
		assert selector_matches(actual, element) == selector_matches(expected, element)
	}
}

fn test_simple_selector_constructor_keeps_complex_and_escaped_inputs_on_full_parser() {
	for source in ['', '.', '#', '-1', '.-1', '.card >> .child', '.card >', '> .x', '.a + .b', '.a ~ .b',
		'.a .b:hover', '.a > > .b', '.a .1bad', '.a '.repeat(17),
		'.card:hover', '*', '[data-x]', 'svg|a', 'β', r'.\63 ard', '.a,.b', '.a/**/.b',
		'.a'.repeat(17)] {
		assert simple_owned_selector(source) == none, source
	}
}

fn test_validated_name_compounds_match_general_selector_metadata() {
	for text in ['.message_12', 'DiV#A#B.row.Card', '.x'.repeat(16), '#A'.repeat(16),
		'  .--leading  ', 'body'] {
		actual := parser_parse_validated_selector(text, .standalone, map[string]bool{}) or { panic(text) }
		full := selector_from_text_impl(text.trim_space())
		assert actual.serialize() == full.serialize()
		assert actual.text() == full.text()
		assert actual.specificity() == full.specificity()
		assert actual.data_.ancestor_hashes == full.data_.ancestor_hashes
		assert actual.data_.can_use_ancestor_filter == full.data_.can_use_ancestor_filter
		assert actual.data_.sibling_invalidation_distance == full.data_.sibling_invalidation_distance
		assert actual.data_.contains_the_nesting_selector == full.data_.contains_the_nesting_selector
		assert actual.data_.contains_part_pseudo_element == full.data_.contains_part_pseudo_element
		assert actual.data_.pseudo_element == unsafe { nil }
	}
	relative := parser_parse_validated_selector('.item', .relative, map[string]bool{}) or { panic('relative') }
	assert relative.compound_selectors()[0].combinator == .descendant
	for text in ['.bad.', 'x|item', '.bad >', '.bad[', '#'] {
		assert parser_parse_validated_selector(text, .standalone, map[string]bool{}) == none, text
	}
}

fn test_name_selector_chains_match_full_parser_and_filter() {
	document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut outer := document.create_element('main')!
	outer.set_attribute_value('id', 'root')
	mut parent := document.create_element('section')!
	parent.set_attribute_value('class', 'panel')
	mut leaf := document.create_element('div')!
	leaf.set_attribute_value('class', 'item active')
	mut outer_node := outer.as_node()
	outer_node.append_child(parent.as_node())!
	mut parent_node := parent.as_node()
	parent_node.append_child(leaf.as_node())!
	for text in ['#root .item', '#root>.item', 'main > section.panel .item.active',
		'main\t.panel\n> div', '.missing .item', '.panel>div.active', '.a '.repeat(15) + '.item'] {
		actual := simple_owned_selector(text) or { panic(text) }
		full := selector_from_text_impl(text)
		assert actual.serialize() == full.serialize()
		assert actual.specificity() == full.specificity()
		assert actual.can_use_fast_matches() == full.can_use_fast_matches()
		assert actual.ancestor_hashes() == full.ancestor_hashes()
		assert actual.can_use_ancestor_filter() == full.can_use_ancestor_filter()
		assert selector_matches(actual, leaf) == selector_matches(full, leaf)
	}
}

fn test_single_class_selector_preserves_case_and_owns_the_name_after_buffer_reuse() {
	for text in ['.x', '  .ChatRow_f03A  ', '.--Vendor', '._message-42'] {
		mut bytes := text.bytes()
		input := unsafe { (&bytes[0]).vstring_with_len(bytes.len) }
		actual := simple_owned_selector(input) or { panic(text) }
		for i in 0 .. bytes.len { bytes[i] = 0 }
		expected := selector_from_text_impl(text)
		assert actual.text() == text
		assert actual.specificity() == expected.specificity()
		assert actual.serialize() == expected.serialize()
		assert actual.compound_selectors().len == 1
		compound := actual.compound_selectors()[0]
		assert compound.combinator == expected.compound_selectors()[0].combinator
		assert compound.simple_selectors.len == 1
		simple := compound.simple_selectors[0]
		assert simple.type_ == .class
		assert simple.name().name == text.trim_space()[1..]
		assert simple.name().lowercase_name == simple.name().name.to_lower()
	}
}
