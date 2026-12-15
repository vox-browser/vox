module css

import dom

struct SinglePxCalcCase {
	property PropertyID
	text     string
}

// A calc() of one px value resolves without the general evaluator, to the
// same clamped value; other trees keep the general path.
fn test_single_px_calculations_match_the_general_resolution() {
	for case in [
		SinglePxCalcCase{.margin_top, 'calc(-6px)'},
		SinglePxCalcCase{.width, 'calc(-6px)'},
		SinglePxCalcCase{.width, 'calc(44.25px)'},
		SinglePxCalcCase{.top, 'calc(1e30px)'},
		SinglePxCalcCase{.top, 'calc(-1e39px)'},
		SinglePxCalcCase{.padding_left, 'calc(0.109371px)'},
	] {
		property := case.property
		text := case.text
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

fn single_px_calc_element(document &dom.Document, parent &dom.Node, id string) &dom.Element {
	mut element := document.create_element_ns(dom.namespace_html_uri, 'div') or { panic(err) }
	element.set_attribute_value('id', id)
	mut owner := unsafe { &dom.Node(parent) }
	owner.append_child(element.as_node()) or { panic(err) }
	return element
}

// Box-model edges given as a calc() of one px value resolve to what the
// general path with the element's length context gives, including the
// Chromium policy's single-precision rounding.
fn test_single_px_box_model_lengths_match_the_general_resolution() {
	for chromium in [false, true] {
		mut document := dom.Document.create(dom.url_about_blank())
		defer { document.finalize() }
		document.set_document_type(.html)
		document.set_browsing_context(&dom.BrowsingContext{})
		if chromium { document.set_font_rendering_policy(.chromium) }
		root := single_px_calc_element(document, document.as_node(), 'root')
		target := single_px_calc_element(document, root.as_node(), 'target')
		add_document_author_style_sheet(document, '#target{padding:calc(10.123456789px) calc(-0.109371px) calc(44px) calc(1in);margin:calc(-6px) calc(7.000001px)}')
		css_style_computer_for(document)
		document.update_style()
		properties := computed_properties_for_element(target) or { panic('style') }
		values := unsafe { &ComputedValues(properties) }
		cache := values.computed_layout_cache()
		for edge in [cache.computed_values_padding_.left(), cache.computed_values_padding_.right(),
			cache.computed_values_padding_.top(), cache.computed_values_padding_.bottom(),
			cache.computed_values_margin_.left(), cache.computed_values_margin_.top()] {
			resolved := edge.length_percentage_ or { continue }
			for basis in [CSSPixels.new(0), CSSPixels.new(333)] {
				general := resolved.to_px(properties.length_resolution_context(), basis)
				assert values.resolve_box_model_length(edge, basis) == general, '${resolved.serialize(.normal)} chromium=${chromium}'
			}
		}
	}
}

fn test_single_px_calc_edges_reuse_rounding_and_percentage_keys() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut style := computed_properties_with_initial_values()
	style.subject_element_ = document.create_element('div')!
	values := resolve_computed_values(style)
	mut mutable := unsafe { &MutableComputedValues(style) }
	parsed := parse_css_value_logic(.margin_left, 'calc(-7.01562499px)') or { panic('calc') }
	calc := LengthPercentageOrAuto.from_length_percentage(LengthPercentage.from_calculated(parsed as CalculatedStyleValue))
	zero := LengthPercentageOrAuto.from_length(Length.make_px(0))
	for percentage in [false, true] {
		right := if percentage { LengthPercentageOrAuto.from_percentage(Percentage.new(25)) } else { zero }
		mutable.set_margin(LengthBox.with_values(zero, right, zero, calc))
		for width in [f64(200), 400, 400] {
			edges := values.resolved_box_model_edges(width)
			assert edges == values.uncached_resolved_box_model_edges(width)
			assert edges.margin_left.to_double() < 0
			if percentage { assert edges.margin_right == CSSPixels.new(int(width / 4)) }
		}
		if !disable_resolved_edge_reuse && !disable_px_calc_edge_reuse && !use_general_calc_lengths {
			expected := if percentage { ResolvedBoxEdgeKind.percentage_edges } else { ResolvedBoxEdgeKind.fixed_edges }
			assert style.computed_layout_cache().resolved_edge_memo_.kind == expected
			assert style.computed_layout_cache().resolved_edge_memo_.valid
		}
		document.set_font_rendering_policy(.chromium)
		assert values.resolved_box_model_edges(400) == values.uncached_resolved_box_model_edges(400)
	}
}
