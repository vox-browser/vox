module css

import dom

fn selector_graph_bytes(selector Selector) []u8 {
	return unsafe { (&u8(selector.data_)).vbytes(int(sizeof(SelectorData))).clone() }
}

fn test_a_published_selector_graph_is_never_filled_in_later() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut element := document.create_element('div') or { panic(err) }
	element.set_attribute_value('class', 'a')
	for text in ['.a', '#x .a > b ~ c', 'a + b + c', '.a::before', ':is(.a, #x)::after', '::slotted(.a)', '::part(p)',
		':nth-child(2n+1 of .a)', ':dir(ltr)', ':lang(en)', ':not(:hover)', ':where(#x)', '& .a'] {
		selector := selector_from_text(text)
		before := selector_graph_bytes(selector)
		_ = selector.specificity()
		_ = selector.sibling_invalidation_distance()
		_ = selector.pseudo_element()
		_ = selector.serialize()
		mut context := MatchContext{ subject: element }
		_ = matches(selector, element, none, mut context, none, none, .normal, none)
		assert selector_graph_bytes(selector) == before, text
	}
}

fn test_selector_metadata_matches_the_selector() {
	assert selector_from_text('#x .a.b > c').specificity() == 0x010201
	assert selector_from_text(':is(.a, #x)').specificity() == 0x010000
	assert selector_from_text(':where(#x)').specificity() == 0
	assert selector_from_text(':nth-child(2n of #x)').specificity() == 0x010100
	assert selector_from_text('::highlight(*)').specificity() == 0
	assert selector_from_text('a + b + c').sibling_invalidation_distance() == 2
	assert selector_from_text('a ~ b').sibling_invalidation_distance() == selector_unbounded_sibling_invalidation_distance
	assert selector_from_text('a b').sibling_invalidation_distance() == 0
	assert Selector{}.specificity() == 0
	assert Selector{}.sibling_invalidation_distance() == 0
	assert Selector{}.pseudo_element() == none
}

fn test_the_target_pseudo_element_is_the_payload_of_its_simple_selector() {
	selector := selector_from_text('.a::before')
	compounds := selector.compound_selectors()
	simples := compounds[compounds.len - 1].simple_selectors
	payload := unsafe { &simples[simples.len - 1] }.pseudo_element_payload()
	assert voidptr(payload) != unsafe { nil }
	assert voidptr(selector.data_.pseudo_element) == voidptr(payload)
	assert selector.pseudo_element()?.type_ == .before
	// A selector without a payload still targets a pseudo-element.
	bare := create_selector('', [CompoundSelector{ simple_selectors: [SimpleSelector{ type_: .pseudo_element }] }])
	assert bare.pseudo_element()?.type_ == PseudoElementSelector{}.type_
	assert selector_from_text('.a').pseudo_element() == none
}

fn test_selector_records_hold_no_optionals() {
	assert sizeof(SelectorData) <= 176
	slotted := selector_from_text('::slotted(.a)').pseudo_element()?
	assert slotted.argument_selector()?.serialize() == '.a'
	assert selector_from_text('::before').pseudo_element()?.argument_selector() == none
	dir := selector_from_text(':dir(rtl)').compound_selectors()[0].simple_selectors[0].pseudo_class()
	assert dir.has_ident && dir.ident.keyword == .rtl
	assert !selector_from_text(':hover').compound_selectors()[0].simple_selectors[0].pseudo_class().has_ident
}
