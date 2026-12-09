module css

// A calc() of one px value resolves without the general evaluator, to the
// same clamped value; other trees keep the general path.
fn test_single_px_calculations_match_the_general_resolution() {
	for property, text in {
		PropertyID.margin_top: 'calc(-6px)'
		.width:                 'calc(-6px)'
		.width:                 'calc(44.25px)'
		.top:                   'calc(1e30px)'
		.padding_left:          'calc(0.109371px)'
	} {
		parsed := parse_css_value_logic(property, text) or { continue }
		if parsed !is CalculatedStyleValue { continue }
		calculated := parsed as CalculatedStyleValue
		general := calculated.resolve_general_length(CalculationResolutionContext{}) or { panic(text) }
		if fast := calculated.single_px_length() {
			assert Length.make_px(fast) == general, text
		} else {
			assert use_general_calc_lengths, 'no single px value for ${text}'
		}
		assert calculated.resolve_length(CalculationResolutionContext{}) or { panic(text) } == general
		assert Length.resolve_calculated(calculated, LengthResolutionContext{}, Length.make_px(100)) == general
	}
	for text in ['calc(50% + 2px)', 'calc(2em)', 'min(384px, 88%)'] {
		parsed := parse_css_value_logic(.width, text) or { continue }
		if parsed is CalculatedStyleValue {
			assert parsed.single_px_length() == none, text
		}
	}
	// Absolute units fold to px when parsed.
	inches := parse_css_value_logic(.width, 'calc(1in)') or { panic('calc(1in)') }
	if inches is CalculatedStyleValue {
		assert inches.resolve_length(CalculationResolutionContext{}) or { panic('1in') } == Length.make_px(96)
	}
}
