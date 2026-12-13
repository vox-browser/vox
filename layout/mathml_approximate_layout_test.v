module layout

import html

fn mathml_test_node(root &Node, id string) ?&Node {
	if dom_node := root.dom_node() {
		if element := dom_node.as_element() {
			if element.get_attribute_value('id') == id {
				return root
			}
		}
	}
	for child in root.children() {
		if found := mathml_test_node(child, id) {
			return found
		}
	}
	return none
}

fn mathml_test_used(result DocumentLayoutResult, id string) &UsedValues {
	node := mathml_test_node(result.root, id) or { panic('missing #${id}') }
	styled := node.as_node_with_style() or { panic('#${id} has no style') }
	return result.used_values_for(styled) or { panic('#${id} has no used values') }
}

fn mathml_test_text_count(root &Node) int {
	mut count := if root.is_text_node() { 1 } else { 0 }
	for child in root.children() {
		count += mathml_test_text_count(child)
	}
	return count
}

// KaTeX's MathML output (as ChatGPT renders it) laid out every <mi> and <mo>
// as its own block, one glyph per line.
fn test_mathml_row_lays_out_its_tokens_on_one_line() {
	document := html.parse_document('<!doctype html><style>body { margin:0; font:16px/20px Arial }</style>
	<p id="p" style="width:600px">The capital of Italy is <b>Rome</b> <math id="m"><semantics><mrow><mi>I</mi><mi>t</mi><mi>a</mi><mi>l</mi><mi>i</mi><mi>a</mi><mi>n</mi><mo>:</mo><mo>∗</mo><mi>R</mi><mi>o</mi><mi>m</mi><mi>a</mi><mo>∗</mo></mrow><annotation encoding="application/x-tex">Italian: *Roma*</annotation></semantics></math>. 🇮🇹</p>')
	result := run_document_layout(document, 800, 600) or { panic('layout failed') }
	assert mathml_test_used(result, 'p').line_boxes.len == 1
	math_used := mathml_test_used(result, 'm')
	assert math_used.line_boxes.len == 1
	assert math_used.content_height().to_double() < 40
	assert math_used.content_width().to_double() > 60
}

fn test_mathml_ignores_white_space_between_row_children() {
	document := html.parse_document('<!doctype html><style>body { margin:0; font:16px/20px Arial }</style>
	<div><math id="spaced"><mrow>
		<mi>x</mi>
		<mo>=</mo>
		<mn>1</mn>
	</mrow></math></div>
	<div><math id="tight"><mrow><mi>x</mi><mo>=</mo><mn>1</mn></mrow></math></div>')
	result := run_document_layout(document, 800, 600) or { panic('layout failed') }
	spaced := mathml_test_node(result.root, 'spaced') or { panic('missing #spaced') }
	tight := mathml_test_node(result.root, 'tight') or { panic('missing #tight') }
	assert mathml_test_text_count(spaced) == 3
	assert mathml_test_text_count(tight) == 3
	assert mathml_test_used(result, 'spaced').content_width() == mathml_test_used(result, 'tight').content_width()
}

fn test_mathml_fraction_stacks_numerator_over_denominator() {
	document := html.parse_document('<!doctype html><style>body { margin:0; font:16px/20px Arial }</style>
	<p id="p">x <math id="m"><mfrac id="frac"><mn id="num">1</mn><mrow id="den"><mn>2</mn><mo>+</mo><mi>y</mi></mrow></mfrac></math> y</p>')
	result := run_document_layout(document, 800, 600) or { panic('layout failed') }
	assert mathml_test_used(result, 'p').line_boxes.len == 1
	numerator := mathml_test_used(result, 'num')
	denominator := mathml_test_used(result, 'den')
	assert numerator.offset.y_.to_double() < denominator.offset.y_.to_double()
	assert numerator.border_box_height().to_double() > 0
	// The fraction bar spans the wider denominator.
	assert numerator.content_width() == denominator.content_width()
	stacked := numerator.border_box_height().to_double() + denominator.border_box_height().to_double()
	assert mathml_test_used(result, 'frac').content_height().to_double() >= stacked
}

fn test_mathml_infix_operators_are_spaced_but_fences_are_not() {
	document := html.parse_document('<!doctype html><style>body { margin:0; font:16px/20px Arial }</style>
	<div><math id="infix"><mi>x</mi><mo>=</mo><mn>1</mn></math></div>
	<div><math id="fence"><mi>x</mi><mo stretchy="false">=</mo><mn>1</mn></math></div>
	<div><math id="prefix"><mo>=</mo><mi>x</mi><mn>1</mn></math></div>')
	result := run_document_layout(document, 800, 600) or { panic('layout failed') }
	infix := mathml_test_used(result, 'infix').content_width().to_double()
	fence := mathml_test_used(result, 'fence').content_width().to_double()
	prefix := mathml_test_used(result, 'prefix').content_width().to_double()
	assert infix > fence + 5
	assert prefix == fence
}
