module css

fn test_radial_size_compares_length_components_as_style_values() {
	ten := RadialSizeStyleValueComponent(StyleValue(LengthStyleValue.create(Length.make_px(10))))
	twenty := RadialSizeStyleValueComponent(StyleValue(LengthStyleValue.create(Length.make_px(20))))
	extent := RadialSizeStyleValueComponent(RadialExtentComponent{ extent: .closest_side })
	size := RadialSizeStyleValue.create([ten])

	assert size.properties_equal(RadialSizeStyleValue.create([ten]))
	assert !size.properties_equal(RadialSizeStyleValue.create([twenty]))
	assert !size.properties_equal(RadialSizeStyleValue.create([extent]))
}
