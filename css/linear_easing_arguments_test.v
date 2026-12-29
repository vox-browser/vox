module css

fn test_linear_easing_requires_two_arguments_before_expanding_stop_positions() {
	for property in [PropertyID.animation_timing_function, .transition_timing_function] {
		for source in ['linear(0)', 'linear(0 0% 100%)', 'linear(1 50%)'] {
			assert parse_css_value_logic(property, source) == none, source
		}
		assert parse_css_value_logic(property, 'linear(0, 1)') != none
		assert parse_css_value_logic(property, 'linear(0 0% 25%, 1)') != none
	}
}
