module css

import dom

fn test_unmatched_font_family_uses_the_initial_serif_family() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	for policy in [dom.FontRenderingPolicy.libweb, .chromium] {
		document.set_font_rendering_policy(policy)
		computer := FontComputer.create_for_document(document)
		for weight in [400, 700] {
			mut initial := ComputedProperties.new()
			initial.set_property_without_modifying_flags(.font_family, &dom.StyleValue{css_text: 'serif'})
			initial.set_property_without_modifying_flags(.font_weight, &dom.StyleValue{css_text: weight.str()})
			mut missing := ComputedProperties.new()
			missing.set_property_without_modifying_flags(.font_family,
				&dom.StyleValue{css_text: '"Vox nonexistent font 2579252e7144"'})
			missing.set_property_without_modifying_flags(.font_weight, &dom.StyleValue{css_text: weight.str()})
			expected := initial.first_available_computed_font(computer)
			actual := missing.first_available_computed_font(computer)
			assert actual.typeface.family_name == expected.typeface.family_name
			assert actual.typeface.source_path == expected.typeface.source_path
			assert actual.variations.weight == expected.variations.weight
		}
	}
}
