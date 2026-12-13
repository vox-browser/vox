module css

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
