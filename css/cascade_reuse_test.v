module css

import dom

fn cascade_reuse_child(mut document dom.Document, mut parent dom.Element, tag string, attributes map[string]string) &dom.Element {
	mut element := document.create_element(tag) or { panic(err) }
	for name, value in attributes { element.set_attribute_value(name, value) }
	mut parent_node := parent.as_node()
	parent_node.append_child(element.as_node()) or { panic(err) }
	return element
}

// The complete cascaded structure: every chain in active order and the
// presence bits, with value, source and layer identities.
fn cascade_reuse_dump(cascaded &CascadedProperties, by_text bool) []string {
	mut out := []string{}
	for id in cascaded.entry_heads_.active {
		mut index := cascaded.entry_heads_.get(id)
		mut chain := []string{}
		for index >= 0 {
			node := cascaded.entry_node(index)
			entry := node.entry
			root := if r := entry.source_shadow_root { u64(voidptr(r)) } else { u64(0) }
			value := if by_text { entry.property.value.css_text } else { '${u64(voidptr(entry.property.value))}' }
			chain << '${value}:${entry.property.important}:${entry.origin}:${entry.layer_name or { '-' }}:${u64(entry.source)}:${root}'
			index = node.previous
		}
		out << '${id}=${chain.join(' ')}'
	}
	for index, bit in cascaded.contained_properties_cache_ {
		if bit != 0 { out << 'present ${index}' }
	}
	return out
}

fn cascade_reuse_cascade(computer &StyleComputer, element &dom.Element, scope &StyleScope, reuse bool, by_text bool) []string {
	abstract := dom.AbstractElement.new(element, none)
	mut attempted := PseudoClassBitmap{}
	mut matched_pseudo := false
	set := style_computer_build_matching_rule_set_impl(computer, abstract, mut attempted, &matched_pseudo, .normal, scope)
	mut lease := computer.acquire_cascade_scratch()
	defer { lease.finish() }
	mut cascaded := lease.properties
	if reuse {
		computer.compute_cascaded_values_reusing(mut cascaded, abstract, false, .normal, set, LogicalAliasMappingContext{})
	} else {
		computer.compute_cascaded_values_into(mut cascaded, abstract, false, .normal, set, LogicalAliasMappingContext{}, []PropertyID{})
	}
	return cascade_reuse_dump(cascaded, by_text)
}

// Within a style batch a second element with the same rules, hints and
// custom property environment replays exactly the structure an ordinary
// cascade builds, and records its var() use. Inline styles cascade anew.
fn test_cascade_reuse_replays_the_ordinary_cascade_structure() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	mut html := document.create_element('html') or { panic(err) }
	mut document_node := document.as_node()
	document_node.append_child(html.as_node()) or { panic(err) }
	mut head := cascade_reuse_child(mut document, mut html, 'head', {})
	mut body := cascade_reuse_child(mut document, mut html, 'body', {'style': '--tone: green'})
	mut style := cascade_reuse_child(mut document, mut head, 'style', {})
	mut style_node := style.as_node()
	style_node.append_child(document.create_text_node('.a { color: var(--tone, red) !important; margin: 1px 2px }
		@layer base { .a { padding: 3px; color: blue; margin-top: revert-layer } }
		.a { border-top: 1px solid var(--tone) } .a.b { margin-left: 4px }').as_node()) or { panic(err) }
	first := cascade_reuse_child(mut document, mut body, 'div', {'class': 'a'})
	second := cascade_reuse_child(mut document, mut body, 'div', {'class': 'a'})
	other := cascade_reuse_child(mut document, mut body, 'div', {'class': 'a b'})
	inline := cascade_reuse_child(mut document, mut body, 'div', {'class': 'a', 'style': 'padding: 9px'})
	document.update_style()
	computer := css_style_computer_for(document)
	scope := css_style_scope_for_document(document)
	mut fresh := map[string][]string{}
	for name, element in {'first': first, 'second': second, 'other': other, 'inline': inline} {
		fresh[name] = cascade_reuse_cascade(computer, element, scope, false, true)
	}
	computer.begin_computed_property_page_batch()
	first_identities := cascade_reuse_cascade(computer, first, scope, true, false)
	mut second_element := unsafe { &dom.Element(second) }
	second_element.reset_style_dependency_flags()
	second_identities := cascade_reuse_cascade(computer, second, scope, true, false)
	reused_first := cascade_reuse_cascade(computer, first, scope, true, true)
	reused_second := cascade_reuse_cascade(computer, second, scope, true, true)
	reused_other := cascade_reuse_cascade(computer, other, scope, true, true)
	reused_inline := cascade_reuse_cascade(computer, inline, scope, true, true)
	cache := computer.cascade_reuse_
	assert cache != unsafe { nil }
	// first and other are stored; second replays first's entry; inline bypasses.
	assert cache.entries.len == 2
	computer.end_computed_property_page_batch()
	// The replay is the first element's cascade, value for value.
	assert second_identities == first_identities
	assert reused_first == fresh['first']
	assert reused_second == fresh['second']
	assert reused_other == fresh['other']
	assert reused_inline == fresh['inline']
	assert reused_second.len > 6
	assert second.style_uses_var_css_function()
}

// Substitutions reading more than the custom property environment stop the
// cascade being recorded.
fn test_cascade_reuse_records_only_environment_substitutions() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := document.create_element('div') or { panic(err) }
	computer := css_style_computer_for(document)
	computer.begin_computed_property_page_batch()
	defer { computer.end_computed_property_page_batch() }
	mut owner := unsafe { &StyleComputer(computer) }
	owner.cascade_reuse_ = &CascadeReuseCache{recording: true}
	abstract := dom.AbstractElement.new(element, none)
	note_cascade_substitution(abstract, UnresolvedStyleValue{substitution_functions_presence: SubstitutionFunctionsPresence{var: true}})
	assert !owner.cascade_reuse_.blocked && owner.cascade_reuse_.uses_var
	note_cascade_substitution(abstract, UnresolvedStyleValue{substitution_functions_presence: SubstitutionFunctionsPresence{attr: true}})
	assert owner.cascade_reuse_.blocked
}

fn test_cascade_reuse_lookup_workspace_belongs_to_its_lease() {
	if allocate_cascade_reuse_keys { return }
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := document.create_element('div') or { panic(err) }
	abstract := dom.AbstractElement.new(element, none)
	mut computer := css_style_computer_for(document)
	computer.begin_computed_property_page_batch()
	defer { computer.end_computed_property_page_batch() }
	mut outer := computer.acquire_cascade_scratch()
	defer { outer.finish() }
	mut cascade := outer.properties
	key := computer.cascade_reuse_key(mut cascade, abstract, false, .normal,
		MatchingRuleSet{}, none, []StyleProperty{}) or { panic('missing cascade key') }
	address := voidptr(key.data)
	stored := snapshot_cascade(cascade, key, false)
	assert voidptr(stored.key.data) != address
	mut nested := computer.acquire_cascade_scratch()
	mut inner := nested.properties
	nested_key := computer.cascade_reuse_key(mut inner, abstract, true, .normal,
		MatchingRuleSet{}, none, []StyleProperty{}) or { panic('missing nested cascade key') }
	assert voidptr(nested_key.data) != address
	assert key[1] == 0
	nested.finish()
	refilled := computer.cascade_reuse_key(mut cascade, abstract, true, .normal,
		MatchingRuleSet{}, none, []StyleProperty{}) or { panic('missing refilled cascade key') }
	assert voidptr(refilled.data) == address
	assert refilled[1] == 1
	assert stored.key[1] == 0
}

fn test_cached_cascade_entries_are_shared_until_a_lease_writes() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.enable_native_storage()
	defer { document.release_native_storage() }
	mut storage := document.enter_native_storage()
	defer { storage.finish() }
	computer := StyleComputer.new(document)
	value := &dom.StyleValue{css_text: 'base'}
	override := &dom.StyleValue{css_text: 'override'}

	mut source := computer.acquire_cascade_scratch()
	mut properties := source.properties
	properties.set_property(.color, value, .no, .user_agent, none, unsafe { nil }, none)
	properties.set_property(.color, override, .yes, .author, 'theme', unsafe { nil }, none)
	properties.set_property(.width, value, .no, .author, none, unsafe { nil }, none)
	properties.revert_property(.width, .no, .author)
	snapshot := snapshot_cascade(properties, [], false)
	source.finish()

	mut first := computer.acquire_cascade_scratch()
	mut first_properties := first.properties
	replay_cascade(mut first_properties, snapshot)
	mut second := computer.acquire_cascade_scratch()
	mut second_properties := second.properties
	replay_cascade(mut second_properties, snapshot)
	if !copy_cached_cascade_entries {
		index := first_properties.winning_entry_index(.color)
		assert voidptr(first_properties.entry_node(index)) == voidptr(second_properties.entry_node(index))
	}
	second_properties.revert_layer_property(.color, .yes, 'theme')
	second_properties.set_property(.height, value, .no, .author, none, unsafe { nil }, none)
	assert second_properties.allocated_entry_count_ == snapshot.entry_count
	assert voidptr(second_properties.property(.color)?) == voidptr(value)
	assert voidptr(first_properties.property(.color)?) == voidptr(override)
	assert first_properties.property(.height) == none
	second.finish()

	first_properties.set_property(.color, value, .yes, .author, 'theme', unsafe { nil }, none)
	assert voidptr(first_properties.property(.color)?) == voidptr(value)
	first.finish()

	mut later := computer.acquire_cascade_scratch()
	mut later_properties := later.properties
	assert later_properties.property(.color) == none
	replay_cascade(mut later_properties, snapshot)
	assert voidptr(later_properties.property(.color)?) == voidptr(override)
	assert later_properties.property(.width) == none
	assert later_properties.property(.height) == none
	later.finish()
	assert later_properties.owned_entry_chunks_ == none
	assert later_properties.property(.color) == none
}

fn test_replay_restores_head_order_positions_and_retained_empty_keys() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	computer := StyleComputer.new(document)
	mut lease := computer.acquire_cascade_scratch()
	mut source := lease.properties
	value := &dom.StyleValue{css_text: 'test'}
	for index in 1 .. 130 {
		source.set_property(unsafe { PropertyID(index) }, value, .no, .author, none, unsafe { nil }, none)
	}
	removed := unsafe { PropertyID(3) }
	source.revert_property(removed, .no, .author)
	reference := snapshot_cascade(source, [], false)
	snapshot := snapshot_cascade_impl(source, [], false, true)
	assert snapshot.present.len == 0
	assert reference.present.len == 128
	lease.finish()
	for round in 0 .. 2 {
		mut current := computer.acquire_cascade_scratch()
		mut properties := current.properties
		buffer := properties.entry_heads_.active.data
		replay_cascade(mut properties, snapshot)
		assert properties.entry_heads_.active.data == buffer
		assert properties.entry_heads_.active.len == 128
		for index, bit in properties.contained_properties_cache_ {
			assert (bit != 0) == (u16(index) in reference.present)
		}
		assert properties.entry_heads_.contains(removed)
		assert properties.entry_heads_.get(removed) == -1
		for i, head in snapshot.heads {
			assert properties.entry_heads_.active[i] == head.id
			assert properties.entry_heads_.get(head.id) == head.index
			assert properties.entry_heads_.positions[int(head.id)] == i + 1
		}
		properties.revert_property(snapshot.heads[round].id, .no, .author)
		last := snapshot.heads.last().id
		assert properties.entry_heads_.active[round] == last
		assert properties.entry_heads_.positions[int(last)] == round + 1
		properties.contained_properties_cache_[int(removed)] = 255
		current.finish()
		for bit in properties.contained_properties_cache_ { assert bit == 0 }
	}
}

fn test_cascade_key_matches_append_encoding_across_growth_and_refill() {
	if disable_cascade_reuse || allocate_cascade_reuse_keys { return }
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut element := document.create_element_ns(dom.namespace_html_uri, 'div')!
	shadow := element.attach_shadow(dom.ShadowRootInit{mode: .open})!
	abstract := dom.AbstractElement.new(element, none)
	mut computer := css_style_computer_for(document)
	computer.begin_computed_property_page_batch()
	defer { computer.end_computed_property_page_batch() }
	mut lease := computer.acquire_cascade_scratch()
	defer { lease.finish() }
	mut scratch := lease.properties
	mut independent := CascadedProperties.new()
	rule := ScopedMatchingRule{rule: &MatchingRule{}}
	scoped := ScopedMatchingRule{rule: &MatchingRule{}, shadow_root: shadow}
	hints := [StyleProperty{property_id: .color, value: &dom.StyleValue{css_text: 'red'}, important: .yes}]
	context := LogicalAliasMappingContext{direction: .rtl}
	mut saved := []u64{}
	for count in [0, 48, 1, 48] {
		rules := MatchingRuleSet{
			user_agent_rules: [rule]
			user_rules: [scoped]
			author_rules: [LayerMatchingRules{qualified_layer_name: 'theme', rules: []ScopedMatchingRule{len: count, init: scoped}},
				LayerMatchingRules{rules: [rule, scoped]}]
		}
		expected := computer.cascade_reuse_key(mut independent, abstract, true, .normal, rules, context, hints)?
		actual := computer.cascade_reuse_key(mut scratch, abstract, true, .normal, rules, context, hints)?
		assert actual.len == 26 + 2 * count
		assert actual == expected
		if count == 48 {
			if saved.len > 0 { assert actual == saved }
			saved = actual.clone()
		}
	}
}
