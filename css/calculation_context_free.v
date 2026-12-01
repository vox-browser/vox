module css

// Calculations may retain a tree even when they resolve without an element or
// reference box. Check that property instead of requiring a numeric root.
pub fn (value CalculatedStyleValue) is_fully_simplified() bool {
	mut nodes := value.node.clone()
	if nodes.len != 1 {
		mut parser := Parser.from_css_text(value.serialize(.normal))
		mut tokens := ComponentValueStream.new(parser.component_values)
		parsed := parser.parse_calculated_value_with_context(mut tokens, value.calculation_context, true) or {
			return false
		}
		if tokens.has_more_tokens() {
			return false
		}
		if parsed is CalculatedStyleValue {
			nodes = parsed.node.clone()
		}
	}
	if nodes.len != 1 {
		return false
	}
	node := simplify_calc(nodes[0], value.calculation_context)
	// Native length contexts are not optional. Reject relative leaves before
	// evaluation so an empty context cannot turn them into zero-pixel lengths.
	if calc_node_contains_relative_length(node) {
		return false
	}
	return resolve_calc_node(node, value.calculation_context, CalculationResolutionContext{}) != none
}

fn calc_node_contains_relative_length(node CalcNode) bool {
	match node {
		CalcNumeric {
			if node.kind == .length {
				unit := string_to_length_unit(node.unit) or { return true }
				return !Length.new(node.value, unit).is_absolute()
			}
		}
		CalcSum, CalcProduct, CalcNegate, CalcInvert, CalcFunction, CalcRandom {
			for child in node.children {
				if calc_node_contains_relative_length(child) {
					return true
				}
			}
		}
		else {}
	}
	return false
}
