module css

fn test_shorthand_range_matches_generated_expansions() {
	mut properties := []PropertyID{}
	$for member in PropertyID.values {
		properties << PropertyID(member.value)
	}
	for id in properties {
		expected := generated_longhands_for_shorthand(id).len > 0
		assert property_is_shorthand(id) == expected, string_from_property_id(id)
	}
	assert !property_is_shorthand(unsafe { PropertyID(-1) })
	assert !property_is_shorthand(unsafe { PropertyID(int(PropertyID.container) + 1) })
}
