module css

import dom

// Prepared for the focused suite after the requested Brave performance gate.
fn logical_context_test_element(document &dom.Document, style string) dom.AbstractElement {
	mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', 'div') or { panic(err) }
	element.set_attribute_value('style', style)
	return dom.AbstractElement.new(element, none)
}

fn logical_context_test_rule(text string) ScopedMatchingRule {
	mut parser := RuleSelectorParser.create(ParsingParams{}, text, 'utf-8')
	parser.defer_style_declarations = true
	sheet := parser.parse_as_css_stylesheet('https://example.test/style.css', none)
	rule := sheet.css_rules().item(0) or { panic('missing rule') }
	return ScopedMatchingRule{rule: &MatchingRule{rule: rule}}
}

fn test_physical_properties_still_compute_direction_and_writing_mode() {
	document := dom.Document.create(dom.url_about_blank())
	element := logical_context_test_element(document, 'direction:rtl;writing-mode:vertical-rl;margin-left:13px')
	computer := StyleComputer.new(document)
	rules := MatchingRuleSet{author_rules: [LayerMatchingRules{}]}
	assert !cascade_logical_mapping_inputs(element, rules).has_logical_aliases
	// The public context query must retain its own observable semantics.
	context := computer.compute_logical_alias_mapping_context(element, .normal, rules)
	assert context.direction == .rtl
	assert context.writing_mode == .vertical_rl
	computed := computer.compute_style(element)
	assert computed.direction() == .rtl
	assert computed.writing_mode() == .vertical_rl
	assert computed.property(.margin_left, .no)?.css_text == '13px'
}

fn test_logical_aliases_use_inherited_vertical_rtl_flow() {
	document := dom.Document.create(dom.url_about_blank())
	parent := logical_context_test_element(document, 'direction:rtl;writing-mode:vertical-rl')
	child := logical_context_test_element(document, 'margin-inline-start:17px; padding-block-start:9px')
	mut parent_node := parent.element().as_node()
	parent_node.append_child(child.element().as_node()) or { panic(err) }
	computer := StyleComputer.new(document)
	mut mutable_parent := parent
	mutable_parent.set_computed_properties(computed_properties_to_dom(computer.compute_style(parent)))
	assert cascade_logical_mapping_inputs(child, MatchingRuleSet{}).has_logical_aliases
	computed := computer.compute_style(child)
	assert computed.property(.margin_bottom, .no)?.css_text == '17px'
	assert computed.property(.padding_right, .no)?.css_text == '9px'
}

fn test_lazy_logical_rules_in_each_cascade_origin_and_layer_keep_mapping() {
	document := dom.Document.create(dom.url_about_blank())
	element := logical_context_test_element(document, 'direction:rtl')
	rule := logical_context_test_rule('div { margin-inline-start: 19px !important; }')
	computer := StyleComputer.new(document)
	for origin in 0 .. 3 {
		mut rules := MatchingRuleSet{author_rules: [LayerMatchingRules{}]}
		if origin == 0 { rules.user_agent_rules = [rule] }
		if origin == 1 { rules.user_rules = [rule] }
		if origin == 2 { rules.author_rules << LayerMatchingRules{qualified_layer_name: 'layer' rules: [rule]} }
		assert cascade_logical_mapping_inputs(element, rules).has_logical_aliases
		context := computer.logical_alias_context_for_cascade(element, .normal, rules)
		assert context.direction == .rtl
		cascaded := computer.compute_cascaded_values(element, false, .normal, rules, context, [])
		assert cascaded.property(.margin_right)?.css_text == '19px'
	}
}

fn test_cssom_mutation_refreshes_alias_metadata_and_preserves_importance_mask() {
	mut declaration := CSSStyleProperties.create()
	declaration.set_property('color', 'red', 'important')!
	assert !typed_declaration_properties(declaration).may_have_logical_aliases
	assert declaration.typed_properties_cache_.importance_mask == 2
	declaration.set_property('margin-inline-start', '7px', '')!
	assert typed_declaration_properties(declaration).may_have_logical_aliases
	assert declaration.typed_properties_cache_.importance_mask == 3
	declaration.remove_property('margin-inline-start')!
	assert !typed_declaration_properties(declaration).may_have_logical_aliases
	assert declaration.typed_properties_cache_.importance_mask == 2
}

fn test_unexpanded_variable_shorthand_and_pseudo_rules_stay_conservative() {
	mut declaration := CSSStyleProperties.create()
	declaration.properties << CSSStyleProperty{name: 'margin-inline' value: 'var(--gap)'}
	assert typed_declaration_properties(declaration).may_have_logical_aliases
	document := dom.Document.create(dom.url_about_blank())
	base := logical_context_test_element(document, '')
	pseudo := dom.AbstractElement.new(base.element(), .before)
	rule := logical_context_test_rule('div::before { padding-inline-start: 11px; }')
	assert cascade_logical_mapping_inputs(pseudo, MatchingRuleSet{
		author_rules: [LayerMatchingRules{rules: [rule]}]
	}).has_logical_aliases
}

fn test_physical_svg_hints_keep_flow_properties_in_the_final_cascade() {
	document := dom.Document.create(dom.url_about_blank())
	mut svg := document.create_element_ns('http://www.w3.org/2000/svg', 'rect') or { panic(err) }
	svg.set_attribute_value('width', '10')
	svg.set_attribute_value('direction', 'rtl')
	svg.set_attribute_value('writing-mode', 'vertical-rl')
	element := dom.AbstractElement.new(svg, none)
	assert cascade_logical_mapping_inputs(element, MatchingRuleSet{}).has_logical_aliases == retain_svg_flow_cascade
	computer := StyleComputer.new(document)
	computed := computer.compute_style(element)
	assert computed.direction() == .rtl
	assert computed.writing_mode() == .vertical_rl
}

fn test_svg_logical_rules_and_inline_style_resolve_presentation_attributes() {
	document := dom.Document.create(dom.url_about_blank())
	mut svg := document.create_element_ns('http://www.w3.org/2000/svg', 'rect') or { panic(err) }
	svg.set_attribute_value('direction', 'rtl')
	element := dom.AbstractElement.new(svg, none)
	computer := StyleComputer.new(document)
	rules := MatchingRuleSet{author_rules: [LayerMatchingRules{
		rules: [logical_context_test_rule('rect { margin-inline-start: 8px }')]
	}]}
	context := computer.logical_alias_context_for_cascade(element, .normal, rules)
	assert context.direction == .rtl
	cascaded := computer.compute_cascaded_values(element, false, .normal, rules, context, [])
	assert cascaded.property(.margin_right)?.css_text == '8px'
	svg.set_attribute_value('style', 'padding-inline-start:12px')
	assert cascade_logical_mapping_inputs(element, MatchingRuleSet{}).has_logical_aliases
	assert computer.compute_style(element).property(.padding_right, .no)?.css_text == '12px'
}

fn test_physical_html_presentational_hints_survive_fast_path() {
	document := dom.Document.create(dom.url_about_blank())
	mut cell := document.create_element_ns('http://www.w3.org/1999/xhtml', 'td') or { panic(err) }
	cell.set_attribute_value('width', '23')
	cell.set_attribute_value('bgcolor', '#112233')
	element := dom.AbstractElement.new(cell, none)
	assert !cascade_logical_mapping_inputs(element, MatchingRuleSet{}).has_logical_aliases
	computer := StyleComputer.new(document)
	context := computer.logical_alias_context_for_cascade(element, .normal, MatchingRuleSet{})
	cascaded := computer.compute_cascaded_values(element, false, .normal, MatchingRuleSet{}, context, [])
	assert cascaded.property(.width)?.css_text == '23px'
	assert cascaded.property(.background_color)?.css_text == 'rgb(17, 34, 51)'
}

fn test_all_shorthand_preserves_local_writing_mode_reset_before_mapping() {
	document := dom.Document.create(dom.url_about_blank())
	mut parent := logical_context_test_element(document, 'direction:rtl;writing-mode:vertical-rl')
	child := logical_context_test_element(document, 'all:initial;margin-inline-start:17px')
	mut parent_node := parent.element().as_node()
	parent_node.append_child(child.element().as_node()) or { panic(err) }
	computer := StyleComputer.new(document)
	parent.set_computed_properties(computed_properties_to_dom(computer.compute_style(parent)))
	rules := MatchingRuleSet{author_rules: [LayerMatchingRules{}]}
	inputs := cascade_logical_mapping_inputs(child, rules)
	assert inputs.has_logical_aliases
	assert inputs.needs_flow_cascade
	context := computer.logical_alias_context_for_cascade(child, .normal, rules)
	assert context.writing_mode == .horizontal_tb
	assert context.direction == .rtl
	computed := computer.compute_style(child)
	assert computed.property(.margin_right, .no)?.css_text == '17px'
}

fn test_later_cascade_origin_can_override_inherited_flow_for_logical_aliases() {
	document := dom.Document.create(dom.url_about_blank())
	element := logical_context_test_element(document, '')
	computer := StyleComputer.new(document)
	rules := MatchingRuleSet{
		user_agent_rules: [logical_context_test_rule('div { padding-inline-start:11px }')]
		author_rules: [LayerMatchingRules{
			rules: [logical_context_test_rule('div { direction:rtl; writing-mode:vertical-lr }')]
		}]
	}
	context := computer.logical_alias_context_for_cascade(element, .normal, rules)
	assert context.direction == .rtl
	assert context.writing_mode == .vertical_lr
	cascaded := computer.compute_cascaded_values(element, false, .normal, rules, context, [])
	assert cascaded.property(.padding_bottom)?.css_text == '11px'
}

fn test_svg_position_try_keeps_flow_mapping_without_other_logical_declarations() {
	document := dom.Document.create(dom.url_about_blank())
	mut svg := document.create_element_ns('http://www.w3.org/2000/svg', 'rect') or { panic(err) }
	svg.set_attribute_value('direction', 'rtl')
	element := dom.AbstractElement.new(svg, none)
	mut override := CSSStyleProperties.create()
	override.set_property('margin-inline-start', '21px', '')!
	computed := compute_position_try_style(element, override)
	assert computed.property(.margin_right, .no)?.css_text == '21px'
}

fn test_combined_mapping_scan_checks_later_author_layers_and_inline_variables() {
	document := dom.Document.create(dom.url_about_blank())
	element := logical_context_test_element(document, '')
	flow := logical_context_test_rule('div { direction: rtl; margin-inline-start: 8px; }')
	custom := logical_context_test_rule('div { --gap: 7px; }')
	mut rules := MatchingRuleSet{
		user_agent_rules: [custom]
		user_rules: [custom]
		author_rules: [LayerMatchingRules{rules: [flow]}]
	}
	assert !collect_mapping_inputs(element, rules, true).has_author_custom_properties
	rules.author_rules << LayerMatchingRules{rules: [custom]}
	inputs := collect_mapping_inputs(element, rules, true)
	assert inputs.has_author_custom_properties
	assert inputs.has_logical_aliases && inputs.needs_flow_cascade
	inline_element := logical_context_test_element(document, '--gap: 11px')
	assert !collect_mapping_inputs(inline_element, MatchingRuleSet{}, true).has_author_custom_properties
	rules.author_rules.delete_last()
	assert collect_mapping_inputs(inline_element, rules, true).has_author_custom_properties
	pseudo := dom.AbstractElement.new(inline_element.element(), .before)
	assert !collect_mapping_inputs(pseudo, rules, true).has_author_custom_properties
}

fn test_important_cascade_tracks_inline_layers_and_live_declaration_changes() {
	document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := logical_context_test_element(document, 'height:17px!important')
	computer := StyleComputer.new(document)
	first := logical_context_test_rule('div { width:11px }')
	last := logical_context_test_rule('div { width:23px; height:9px }')
	rules := MatchingRuleSet{
		author_rules: [
			LayerMatchingRules{qualified_layer_name: 'first', rules: [first]},
			LayerMatchingRules{rules: [last]},
		]
	}
	rule := first.rule.rule or { panic('first rule') }
	inline_values := computer.compute_cascaded_values(element, false, .normal, rules, none, [])
	assert inline_values.property(.height)?.css_text == '17px'
	plain := logical_context_test_element(document, '')
	for index, expected in ['23px', '31px', '23px'] {
		if index > 0 {
			mut style := rule.style() or { panic('style') }
			style.set_property('width', '31px', if index == 1 { 'important' } else { '' })!
		}
		values := computer.compute_cascaded_values(plain, false, .normal, rules, none, [])
		assert values.property(.width)?.css_text == expected
		assert values.property(.height)?.css_text == '9px'
	}
}
