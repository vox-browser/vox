module css

import platform

fn assert_owned_invalidation_matches_reference(actual &StyleInvalidationData, expected &StyleInvalidationData) {
	assert actual.invalidation_plans.keys() == expected.invalidation_plans.keys()
	for key, plan in expected.invalidation_plans {
		assert invalidation_plans_equal(actual.invalidation_plans[key], plan), key
		assert actual.invalidation_plan_properties[key] == expected.invalidation_plan_properties[key]
	}
	assert actual.ids_used_in_has_selectors == expected.ids_used_in_has_selectors
	assert actual.class_names_used_in_has_selectors == expected.class_names_used_in_has_selectors
	assert actual.attribute_names_used_in_has_selectors == expected.attribute_names_used_in_has_selectors
	assert actual.tag_names_used_in_has_selectors == expected.tag_names_used_in_has_selectors
	assert actual.pseudo_classes_used_in_has_selectors == expected.pseudo_classes_used_in_has_selectors
	assert actual.has_selectors_sensitive_to_featureless_subtree_changes == expected.has_selectors_sensitive_to_featureless_subtree_changes
}

fn test_owned_selector_invalidation_preserves_plan_unions_and_nested_feature_dependencies() {
	mut actual := StyleInvalidationData{}
	mut reference := StyleInvalidationData{}
	for text in ['div', '.root .child', '.root > :is(.first, #second)[flag]', '.root + .next ~ .last',
		'.root:has(> #flag:checked)', '.root:has(+ .next .leaf)', '.root:is(.owner:has(.flag) .tail)',
		':nth-child(2n of .row, [visible]):not(.hidden)', ':host(.state) ::slotted(span.ready)',
		'.root:has(:not(:empty)) .tail', '.root:has(button:disabled)', '.root:has([flag]:focus)',
		'.root > .last'] {
		selector := selector_from_text(text)
		for boundary in [false, true] {
			build_owned_selector_invalidation(mut actual, selector, boundary)
			root := if boundary {
				make_invalidate_whole_subtree_invalidation()
			} else {
				make_invalidate_self_invalidation()
			}
			_ = build_invalidation_sets_for_selector_impl(mut reference, selector, .no, root)
			assert_owned_invalidation_matches_reference(actual, reference)
		}
	}
}

fn test_prepared_selector_projections_preserve_document_invalidation_plans() {
	mut prepared := StyleInvalidationData{}
	mut reference := StyleInvalidationData{}
	for text in ['a:is(.one, #two) > b:has(+ .next)', '.root:has(:not(:empty)) .tail',
		'a + .last', ':host(.state) ::slotted(span.ready)'] {
		selector := selector_from_text(text)
		ordinary := selector_from_text(text)
		prepare_selector_invalidation_projection(selector)
		groups := selector_groups_for_invalidation(selector)
		prepare_selector_invalidation_projection(selector)
		assert selector_groups_for_invalidation(selector).data == groups.data
		for group in groups {
			for simple in group.simple_selectors {
				for child in simple.nested_selectors { assert child.has_invalidation_projection() }
			}
		}
		for boundary in [false, true] {
			build_owned_selector_invalidation(mut prepared, selector, boundary)
			build_owned_selector_invalidation(mut reference, ordinary, boundary)
			assert_owned_invalidation_matches_reference(prepared, reference)
		}
	}
}

fn test_selector_invalidation_subject_matches_keep_positive_dependencies() {
	mut data := StyleInvalidationData{}
	selector := selector_from_text('.parent > .visible[open]:hover')
	prepare_selector_invalidation_projection(selector)
	data.build_invalidation_sets_for_selector(selector)

	parent := data.plan_for_property(InvalidationProperty.class('parent'))?
	assert parent.descendant_rules.len == 1
	subject := parent.descendant_rules[0].match_set
	assert subject.property_count() == 3
	assert invalidation_set_has_stored_key(&subject, '.visible')
	assert invalidation_set_has_stored_key(&subject, '[open]')
	assert invalidation_set_has_stored_key(&subject, ':hover')
	assert data.plan_for_property(InvalidationProperty.attribute('open'))?.invalidate_self

	data.build_invalidation_sets_for_selector(selector_from_text('.other > .shown:not(.hidden)'))
	other := data.plan_for_property(InvalidationProperty.class('other'))?
	assert other.descendant_rules.len == 1
	other_subject := other.descendant_rules[0].match_set
	assert other_subject.property_count() == 1
	assert invalidation_set_has_stored_key(&other_subject, '.shown')
	assert data.plan_for_property(InvalidationProperty.class('hidden'))?.invalidate_self
}

fn test_single_compound_invalidation_flags_match_graph_publication() {
	mut actual := StyleInvalidationData{}
	mut reference := StyleInvalidationData{}
	selectors := ['.root > .child', '.root + .sibling', 'DIV.root#item[DATA-KEY]:hover::before',
		'.root', 'section.root[aria-hidden]', '*', '.outer:is(.root, .child)']
	for index, text in selectors {
		boundary := index == 3 || index == 4
		parsed_reference := selector_from_text(text)
		root := if boundary {
			make_invalidate_whole_subtree_invalidation()
		} else {
			make_invalidate_self_invalidation()
		}
		_ = build_invalidation_sets_for_selector_impl(mut reference, parsed_reference, .no, root)

		mut storage := platform.new_arena('temporary compound selector input')
		entry := storage.enter()
		selector := selector_from_text(text.clone())
		if index % 2 == 0 { prepare_selector_invalidation_projection(selector) }
		storage.leave(entry)
		build_owned_selector_invalidation(mut actual, selector, boundary)
		storage.release()
		assert_owned_invalidation_matches_reference(actual, reference)
	}
	root := actual.plan_for_property(InvalidationProperty.class('root'))?
	assert root.invalidate_self && root.invalidate_whole_subtree
	assert root.descendant_rules.len == 0 && root.sibling_rules.len == 0
	assert actual.plan_for_property(InvalidationProperty.attribute('data-key'))?.invalidate_self
}

fn test_unpublished_selector_dependencies_grow_match_sets_without_retaining_old_maps() {
	mut selectors := []Selector{}
	for index in 0 .. 128 {
		selectors << selector_from_text('.owner > .child-${index}')
		selectors << selector_from_text('.owner + .sibling-${index}')
	}
	mut shared_storage := platform.new_arena('shared selector union test')
	defer { shared_storage.release() }
	shared_entry := shared_storage.enter()
	mut shared := StyleInvalidationData{}
	for selector in selectors { build_owned_selector_invalidation(mut shared, selector, false) }
	shared_storage.leave(shared_entry)

	mut private_storage := platform.new_arena('unpublished selector union test')
	defer { private_storage.release() }
	private_entry := private_storage.enter()
	mut private := StyleInvalidationData{}
	for selector in selectors {
		build_owned_selector_invalidation(mut private, selector, false, unpublished: true)
	}
	private_storage.leave(private_entry)
	assert_owned_invalidation_matches_reference(&private, &shared)
	plan := private.plan_for_property(InvalidationProperty.class('owner'))?
	assert plan.descendant_rules[0].match_set.property_count() == 128
	assert plan.sibling_rules[0].match_set.property_count() == 128
	$if prealloc {
		private_bytes := private_storage.usage().used
		shared_bytes := shared_storage.usage().used
		assert private_bytes * 2 < shared_bytes, '${private_bytes} private and ${shared_bytes} shared bytes'
		println('Unpublished dependencies retained ${private_bytes} bytes versus ${shared_bytes} bytes')
	}
}

fn test_owned_selector_invalidation_plan_outlives_temporary_selector_storage() {
	mut storage := platform.new_arena('temporary selector input')
	entry := storage.enter()
	selector := selector_from_text('.owned-root:has(> #owned-child:checked) .owned-tail + [owned-flag]'.clone())
	storage.leave(entry)
	mut data := StyleInvalidationData{}
	build_owned_selector_invalidation(mut data, selector, false)
	storage.release()
	assert data.ids_used_in_has_selectors['owned-child']
	assert data.pseudo_classes_used_in_has_selectors[.checked]
	plan := data.plan_for_property(InvalidationProperty.class('owned-tail'))?
	assert plan.sibling_rules.len > 0
	assert plan.sibling_rules[0].match_set.to_string() == '[owned-flag]'
	assert plan.sibling_rules[0].payload.invalidate_self
	assert data.plan_for_property(InvalidationProperty.attribute('owned-flag'))?.invalidate_self
}

fn selector_invalidation_retained_bytes(selector Selector, workspace bool) u64 {
	mut storage := platform.new_arena('selector invalidation budget')
	entry := storage.enter()
	mut data := StyleInvalidationData{}
	if workspace {
		build_owned_selector_invalidation(mut data, selector, false)
	} else {
		_ = build_invalidation_sets_for_selector_impl(mut data, selector, .no, make_invalidate_self_invalidation())
	}
	storage.leave(entry)
	used := storage.usage().used
	storage.release()
	return used
}

fn test_selector_invalidation_workspace_retains_less_than_intermediate_plan_construction() {
	selector := selector_from_text('.owner:is(.one, .two, .three):has(> .child:checked) > .middle:not(.excluded) + [tail]')
	$if prealloc {
		reference := selector_invalidation_retained_bytes(selector, false)
		owned := selector_invalidation_retained_bytes(selector, true)
		assert owned < reference * 8 / 10, 'owned=${owned} reference=${reference}'
	}
}
