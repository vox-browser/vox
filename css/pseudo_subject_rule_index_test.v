module css

import dom

fn test_pseudo_subject_index_preserves_matches_candidate_presence_and_order() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut target := document.create_element('div')!
	target.set_attribute_value('class', 'card active')
	target.set_attribute_value('id', 'target')
	target.set_attribute_value('title', 'value')
	mut scope := css_style_scope_for_document(document)
	scope.populate_new_rule_cache()
	mut cache := scope.rule_cache_for_cascade_origin(.author, none) or { panic('cache') }
	for index, text in ['.card', '.card::before', '#target::after', 'div[title]::before', '*::after',
		'.active:hover::before', '.absent::marker', '.card::before::marker'] {
		selector := selector_from_text(text)
		mut pseudo := ?PseudoElement(none)
		if terminal := selector.pseudo_element() { pseudo = terminal.type_ }
		// Chained pseudo rules record the first target for the coarse existence
		// query, while selector matching uses the terminal pseudo-element.
		if text == '.card::before::marker' { pseudo = PseudoElement.before }
		rule := &MatchingRule{
			rule_index:              uint(index)
			selector:                selector
			cascade_origin:          .author
			contains_pseudo_element: pseudo != none
			pseudo_element:          pseudo
		}
		cache.add_rule(rule, pseudo, false)
		cache.index_pseudo_subject_rule(rule, pseudo, false)
	}
	if !disable_pseudo_subject_rule_index {
		before := cache.indexed_pseudo_subject_target(.before)
		after := cache.indexed_pseudo_subject_target(.after)
		assert before != unsafe { nil }
		assert after != unsafe { nil }
		assert voidptr(before) != voidptr(after)
		assert cache.indexed_pseudo_subject_target(.backdrop) == unsafe { nil }
	}
	computer := StyleComputer.new(document)
	for class_name in ['card active', 'absent', 'other'] {
		target.set_attribute_value('class', class_name)
		for pseudo in [?dom.PseudoElement(none), ?dom.PseudoElement(dom.PseudoElement.before),
			?dom.PseudoElement(dom.PseudoElement.after), ?dom.PseudoElement(dom.PseudoElement.marker),
			?dom.PseudoElement(dom.PseudoElement.backdrop)] {
			abstract := dom.AbstractElement.new(target, pseudo)
			mut actual_attempted := PseudoClassBitmap{}
			actual := style_computer_collect_matching_rules_in_scope(computer, abstract,
				.author, mut actual_attempted, none, scope)
			for kind in [PseudoElement.before, .after, .marker, .backdrop] {
				assert cache.has_candidate_rule_for_pseudo_element(abstract, kind) ==
					cache.has_pseudo_subject_candidate(abstract, kind)
			}
			cache.pseudo_subject_index_ready_ = false
			mut expected_attempted := PseudoClassBitmap{}
			expected := style_computer_collect_matching_rules_in_scope(computer, abstract,
				.author, mut expected_attempted, none, scope)
			cache.pseudo_subject_index_ready_ = true
			assert actual.map(u64(voidptr(it.rule))) == expected.map(u64(voidptr(it.rule)))
			assert actual_attempted == expected_attempted
		}
	}
}

fn test_pseudo_subject_index_leaves_manual_caches_and_scope_crossing_rules_available() {
	mut cache := RuleCache.new()
	assert cache.pseudo_candidate_types() == 0
	selector := selector_from_text('.card::before')
	rule := &MatchingRule{
		selector:                selector
		contains_pseudo_element: true
		pseudo_element:          PseudoElement.before
	}
	cache.add_rule(rule, PseudoElement.before, false)
	assert !cache.pseudo_subject_index_ready_
	assert cache.pseudo_candidate_types() & pseudo_candidate_type_bit(.before) != 0
	assert voidptr(pseudo_subject_rule_cache_for_type(cache, .before) or { panic('fallback') }) == voidptr(cache)
	for slotted in [true, false] {
		crossing := &MatchingRule{
			selector:                     selector
			contains_pseudo_element:      true
			pseudo_element:               PseudoElement.before
			slotted:                      slotted
			contains_part_pseudo_element: !slotted
		}
		cache.add_rule(crossing, PseudoElement.before, false)
		cache.index_pseudo_subject_rule(crossing, PseudoElement.before, false)
	}
	assert cache.slotted_rules.len == 1
	assert cache.part_rules.len == 1
	assert cache.pseudo_subject_index_ == unsafe { nil }
}

fn test_scope_pseudo_candidate_types_follow_layer_append_and_removal() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	element := document.create_element('div')!
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	mut ordinary := dom.AbstractElement.new(element, none)
	first_line := dom.AbstractElement.new(element, .first_line)
	first_line_bit := pseudo_candidate_type_bit(.first_line)
	mut changed := false

	add_document_author_style_sheet(document, '@layer base { div { color: black } }')
	_, _ = computer.recompute_style_with_invalidation(mut ordinary, &changed)
	assert first_line.computed_properties() == none
	if !disable_pseudo_subject_rule_index && !disable_pseudo_candidate_index_lookup {
		prepared := scope.prepare_pseudo_candidate_rules()
		if prepared.available { assert prepared.types & first_line_bit == 0 }
	}

	add_document_author_style_sheet(document, '@layer notes { div::first-line { color: red } }')
	_, _ = computer.recompute_style_with_invalidation(mut ordinary, &changed)
	assert first_line.computed_properties() != none
	prepared := scope.prepare_pseudo_candidate_rules()
	if prepared.available { assert prepared.types & first_line_bit != 0 }

	mut sheet := scope.stylesheets_for_cascade_origin(.author)[1]
	sheet.delete_rule(0)!
	_, _ = computer.recompute_style_with_invalidation(mut ordinary, &changed)
	assert first_line.computed_properties() == none
	if !disable_pseudo_subject_rule_index && !disable_pseudo_candidate_index_lookup {
		updated := scope.prepare_pseudo_candidate_rules()
		if updated.available { assert updated.types & first_line_bit == 0 }
	}
}

// The style pass's indexed query answers as the scan of every bucket does for
// caches a scope built, across layers, origins and pseudo-element kinds.
fn test_indexed_pseudo_candidate_query_matches_bucket_scan_for_scope_caches() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut html := document.create_element('html') or { panic(err) }
	mut document_node := document.as_node()
	document_node.append_child(html.as_node()) or { panic(err) }
	mut style := document.create_element('style') or { panic(err) }
	mut style_node := style.as_node()
	style_node.append_child(document.create_text_node('.card::before{content:"a"} #main::after{content:"b"}
		li::marker{color:red} @layer l{ p.note::first-letter{color:blue} [data-x]::after{content:"c"} }
		*::selection{color:green} .card:hover::after{content:"d"} :is(.one,.two)::before{content:"e"}').as_node()) or { panic(err) }
	mut html_node := html.as_node()
	html_node.append_child(style.as_node()) or { panic(err) }
	mut elements := []&dom.Element{}
	for attributes in [{'class': 'card'}, {'id': 'main'}, {'class': 'note'}, {'data-x': '1'}, {'class': 'two'}, map[string]string{}] {
		for tag in ['div', 'p', 'li'] {
			mut element := document.create_element(tag) or { panic(err) }
			for name, value in attributes { element.set_attribute_value(name, value) }
			html_node.append_child(element.as_node()) or { panic(err) }
			elements << element
		}
	}
	document.update_style()
	scope := css_style_scope_for_document(document)
	mut positives := 0
	for element in elements {
		for dom_pseudo in [dom.PseudoElement.before, .after, .marker, .first_letter, .selection, .first_line] {
			abstract := dom.AbstractElement.new(element, dom_pseudo)
			pseudo := style_scope_pseudo_element_from_dom(dom_pseudo)
			indexed := scope.has_indexed_candidate_rule_for_pseudo_element(abstract, pseudo)
			assert indexed == scope.has_candidate_rule_for_pseudo_element(abstract, pseudo)
			if indexed { positives++ }
		}
	}
	assert positives > elements.len
}

fn test_pseudo_style_recompute_clears_state_after_candidate_rule_removal() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	element := document.create_element('div')!
	add_document_author_style_sheet(document,
		'div::before { --label: "first"; content: var(--label) } div::after { content: "last" }')
	computer := css_style_computer_for(document)
	mut target := dom.AbstractElement.new(element, none)
	before := dom.AbstractElement.new(element, .before)
	after := dom.AbstractElement.new(element, .after)
	mut changed := false
	_, _ = computer.recompute_style_with_invalidation(mut target, &changed)
	assert before.computed_properties() != none
	assert before.custom_property_data() != none
	assert after.computed_properties() != none
	assert element.get_pseudo_element(int(dom.PseudoElement.first_line)) == none

	scope := css_style_scope_for_document(document)
	mut sheet := scope.stylesheets_for_cascade_origin(.author)[0]
	sheet.delete_rule(0)!
	invalidated, _ := computer.recompute_style_with_invalidation(mut target, &changed)
	assert invalidated.needs_layout_tree_rebuild()
	assert before.computed_properties() == none
	assert before.custom_property_data() == none
	assert after.computed_properties() != none
}

fn test_direct_pseudo_lookup_checks_live_target_and_falls_through_to_classes() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut element := document.create_element('div')!
	mut cache := RuleCache.new()
	mut direct := &MatchingRule{pseudo_element: PseudoElement.before}
	cache.rules_by_pseudo_element[.before] = [direct]
	cache.rules_by_class['active'] = [&MatchingRule{pseudo_element: PseudoElement.before}]
	subject := dom.AbstractElement.new(element, .before)
	assert cache.has_pseudo_subject_candidate(subject, .before)
	assert !cache.has_pseudo_subject_candidate(dom.AbstractElement.new(element, .after), .before)
	direct.pseudo_element = PseudoElement.marker
	assert !cache.has_pseudo_subject_candidate(subject, .before)
	assert cache.has_pseudo_subject_candidate(subject, .marker)
	element.set_attribute_value('class', 'active')
	assert cache.has_pseudo_subject_candidate(subject, .before)
}

fn test_direct_pseudo_bucket_is_specific_to_abstract_target_and_rebuilt_after_removal() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	element := document.create_element('div')!
	before := dom.AbstractElement.new(element, .before)
	after := dom.AbstractElement.new(element, .after)
	add_document_author_style_sheet(document, '*::before { box-sizing:border-box } .other::before { content:"x" }')
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	cache := scope.rule_cache_for_cascade_origin(.author, none) or { panic('missing author rules') }
	assert cache.has_indexed_candidate_rule_for_pseudo_element(before, .before)
	assert !cache.has_indexed_candidate_rule_for_pseudo_element(after, .before)
	if direct_pseudo_bucket_bits && !disable_pseudo_subject_rule_index {
		assert cache.pseudo_subject_index_ != unsafe { nil }
		assert cache.pseudo_subject_index_.direct_types & pseudo_candidate_type_bit(.before) != 0
	}
	mut sheet := scope.stylesheets_for_cascade_origin(.author)[0]
	sheet.delete_rule(0)!
	scope.build_rule_cache_if_needed()
	updated := scope.rule_cache_for_cascade_origin(.author, none) or { panic('missing remaining rule') }
	assert !updated.has_indexed_candidate_rule_for_pseudo_element(before, .before)
}

fn test_direct_pseudo_ancestry_requires_a_single_compound_in_the_direct_bucket() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{})
	add_document_author_style_sheet(document, '.parent *::before {color:red} .item::after {color:blue} *::before {color:green}')
	scope := css_style_scope_for_document(document)
	scope.build_rule_cache_if_needed()
	if disable_pseudo_subject_rule_index { return }
	cache := scope.rule_cache_for_cascade_origin(.author, none) or { panic('missing rules') }
	assert cache.pseudo_subject_index_ != unsafe { nil }
	bits := cache.pseudo_subject_index_.ancestor_free_types
	assert (bits & pseudo_candidate_type_bit(.before) != 0) == skip_proven_pseudo_ancestry
	assert bits & pseudo_candidate_type_bit(.after) == 0
	mut sheet := scope.stylesheets_for_cascade_origin(.author)[0]
	sheet.delete_rule(2)!
	scope.build_rule_cache_if_needed()
	updated := scope.rule_cache_for_cascade_origin(.author, none) or { panic('missing rules') }
	assert updated.pseudo_subject_index_ != unsafe { nil }
	assert updated.pseudo_subject_index_.ancestor_free_types & pseudo_candidate_type_bit(.before) == 0
}
