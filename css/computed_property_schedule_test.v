module css

import dom

fn test_initial_inheritance_keeps_dependency_and_respects_nondefault_and_override() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut parent := document.create_element_ns(dom.namespace_html_uri, 'div')!
	mut child := document.create_element_ns(dom.namespace_html_uri, 'div')!
	mut node := parent.as_node()
	node.append_child(child.as_node())!
	parent.set_attribute_value('style', 'direction:rtl')
	child.set_attribute_value('style', 'text-align:center')
	computer := StyleComputer.new(document)
	mut source := dom.AbstractElement.new(parent, none)
	source.set_computed_properties(computed_properties_to_dom(computer.compute_style(source)))
	computed := computer.compute_style(dom.AbstractElement.new(child, none))
	assert computed.is_property_inherited(.visibility)
	assert computed.property(.visibility, .no)?.css_text == 'visible'
	assert computed.direction() == .rtl
	assert !computed.is_property_inherited(.text_align)
	assert computed.property(.text_align, .no)?.css_text == 'center'
}

fn test_computed_property_schedule_preserves_dependency_order_and_ignores_reverted_winners() {
	_ = computed_properties_with_initial_values()
	order := computed_interpolation_property_computation_order()
	assert order.len == number_of_longhand_properties
	mut cascade := CascadedProperties.new()
	value := dom_style_value_from_value_logic(StyleValue(KeywordStyleValue.create(.initial)))
	for id in [PropertyID.z_index, .height, .writing_mode, .background_image, .font_size, .container] {
		cascade.set_property(id, value, .no, .author, none, unsafe { nil }, none)
	}
	cascade.revert_property(.height, .no, .author)
	// The reusable cascade can remember an empty head after rollback.
	cascade.entry_heads_.set(.height, -1)
	schedule := computed_property_schedule(cascade)
	mut actual := []PropertyID{}
	for offset := schedule.next_offset(0); offset < order.len; offset = schedule.next_offset(offset + 1) {
		actual << order[offset]
	}
	mut expected := []PropertyID{}
	for offset, id in order {
		flags := computed_property_order_flags[offset]
		if flags & computation_reuse_inherited_initial != 0 {
			assert computed_interpolation_is_inherited_property(id)
			assert !property_requires_computation_with_inherited_value(id)
			assert !property_affects_computed_font_list(id)
			assert !property_affects_font_metrics(id)
		}
		if id == .visibility {
			assert (flags & computation_reuse_inherited_initial != 0) == !retain_general_inherited_defaults
		}
		assert (flags & computation_inherited_property != 0) == computed_interpolation_is_inherited_property(id)
		assert (flags & computation_with_initial_value != 0) == property_requires_computation_with_initial_value(id)
		assert (flags & computation_with_inherited_value != 0) == property_requires_computation_with_inherited_value(id)
		assert (flags & computation_with_cascaded_value != 0) == property_requires_computation_with_cascaded_value(id)
		index := int(id) - int(first_longhand_property_id())
		if use_full_computed_property_order || computed_interpolation_default_work_cache[index] != 0
			|| cascade.contained_properties_cache_[int(id)] != 0 {
			expected << id
		}
	}
	assert actual == expected
}

fn test_inherited_flag_writes_update_observed_revisions_only_on_change() {
	mut style := computed_properties_with_initial_values()
	mut expected := [computed_property_flag_byte_count]u8{}
	for id in computed_interpolation_property_computation_order() {
		index := int(id) - int(first_longhand_property_id())
		before := style.mutation_revision()
		raw_before := style.computed_property_graph_token_.raw_generation
		style.set_property_inherited(id, .yes)
		expected[index >> 3] |= u8(1) << (index & 7)
		assert style.property_inherited_ == expected
		changed := style.mutation_revision()
		assert changed != before
		raw := style.computed_property_graph_token_.raw_generation
		assert raw != raw_before
		style.set_property_inherited(id, .yes)
		assert style.mutation_revision() == changed
		assert style.computed_property_graph_token_.raw_generation == raw
	}
}

fn test_computed_inheritance_preserves_values_and_resolves_css_wide_defaults() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	parent := document.create_element_ns(dom.namespace_html_uri, 'div')!
	mut child := document.create_element_ns(dom.namespace_html_uri, 'div')!
	mut node := parent.as_node()
	node.append_child(child.as_node())!
	child.set_attribute_value('style', 'direction:ltr')
	computer := StyleComputer.new(document)
	mut source := dom.AbstractElement.new(parent, none)
	for keyword in [Keyword.hidden, .initial, .unset] {
		mut style := computed_properties_with_initial_values()
		value := dom_style_value_from_value_logic(StyleValue(KeywordStyleValue.create(keyword)))
		style.set_property(.visibility, value, .no, .no)
		style.set_property(.direction, dom_style_value_from_value_logic(StyleValue(KeywordStyleValue.create(.rtl))), .no, .no)
		source.set_computed_properties(computed_properties_to_dom(style))
		computed := computer.compute_style(dom.AbstractElement.new(child, none))
		assert computed.is_property_inherited(.visibility)
		assert !computed.is_property_inherited(.direction)
		assert computed.direction() == .ltr
		actual := computed.property(.visibility, .no) or { panic('missing visibility') }
		if keyword == .hidden {
			assert voidptr(actual) == voidptr(value)
		} else {
			assert actual.css_text == 'visible'
		}
	}
}

fn test_inherited_initial_schedule_keeps_local_winners_and_nondefault_values() {
	mut parent := computed_properties_with_initial_values()
	mut child := computed_properties_with_initial_values()
	mut cascade := CascadedProperties.new()
	hidden := dom_style_value_from_value_logic(StyleValue(KeywordStyleValue.create(.hidden)))
	parent.set_property(.visibility, hidden, .no, .no)
	cascade.set_property(.direction, dom_style_value_from_value_logic(StyleValue(KeywordStyleValue.create(.rtl))),
		.no, .author, none, unsafe { nil }, none)
	mut schedule := computed_property_schedule(cascade)
	before := schedule
	schedule.inherit_initial_values(parent, cascade, mut child)
	enabled := !schedule_inherited_defaults && !use_full_computed_property_order && use_computed_property_order_flags
	mut skipped := 0
	for offset, id in computed_interpolation_property_computation_order() {
		eligible := enabled && computed_property_order_flags[offset] & computation_reuse_inherited_initial != 0
			&& id !in [.visibility, .direction]
		assert child.is_property_inherited(id) == eligible
		assert (schedule.next_offset(offset) == offset) == (!eligible && before.next_offset(offset) == offset)
		if eligible { skipped++ }
	}
	if enabled && !retain_general_inherited_defaults { assert skipped > 0 }
	mut observed := computed_properties_with_initial_values()
	revision := observed.mutation_revision()
	mut unchanged := computed_property_schedule(cascade)
	unchanged.inherit_initial_values(parent, cascade, mut observed)
	assert unchanged.words == before.words
	assert observed.mutation_revision() == revision
}
