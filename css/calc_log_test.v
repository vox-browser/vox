module css

import math

// Inspect the math result before top-level CSS numeric conversion censors NaN.
fn raw_log_value(text string) ?f64 {
	mut parser := Parser.from_css_text(text)
	mut tokens := ComponentValueStream.new(parser.component_values)
	value := parse_calculated_value(mut tokens)?
	if value !is CalculatedStyleValue {
		return none
	}
	result := resolve_calc_node(value.node[0], value.calculation_context, CalculationResolutionContext{})?
	return result.value
}

fn test_log_special_arguments_take_precedence_over_change_of_base() {
	for source in ['log(2, 1)', 'log(1, 0)', 'log(0, -2)', 'log(-1, 2)', 'log(1, NaN)'] {
		assert math.is_nan(raw_log_value(source)?), source
	}
	assert math.is_inf(raw_log_value('log(-0, 0.5)')?, -1)
	assert math.is_inf(raw_log_value('log(infinity, 0.5)')?, 1)
	zero := raw_log_value('log(1, 0.5)')?
	assert zero == 0 && !math.signbit(zero)
	assert raw_log_value('log(8, 0.5)')? == -3
}
