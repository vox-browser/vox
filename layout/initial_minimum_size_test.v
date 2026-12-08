module layout

import css
import dom

fn test_initial_used_sizes_apply_the_minimum_after_the_maximum() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	for dimension in ['width', 'height'] {
		mut style := css.ComputedProperties.new()
		property := if dimension == 'width' { css.PropertyID.width } else { css.PropertyID.height }
		minimum := if dimension == 'width' { css.PropertyID.min_width } else { css.PropertyID.min_height }
		maximum := if dimension == 'width' { css.PropertyID.max_width } else { css.PropertyID.max_height }
		style.set_property_without_modifying_flags(property, &dom.StyleValue{css_text: '50px'})
		style.set_property_without_modifying_flags(minimum, &dom.StyleValue{css_text: '100px'})
		style.set_property_without_modifying_flags(maximum, &dom.StyleValue{css_text: '20px'})
		node := NodeWithStyle.new(document, none, style)
		mut state := LayoutState.new()
		values := state.get_mutable(node)
		actual := if dimension == 'width' { values.content_width() } else { values.content_height() }
		assert actual.to_double() == 100, dimension
	}
}

fn test_initial_auto_minimum_does_not_stretch_a_specified_width() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	mut style := css.ComputedProperties.new()
	style.set_property_without_modifying_flags(.display, &dom.StyleValue{css_text: 'block'})
	style.set_property_without_modifying_flags(.width, &dom.StyleValue{css_text: '50px'})
	mut parent := BlockContainer.new(document, none, css.ComputedProperties.new())
	mut box := BlockContainer.new(document, none, style)
	parent.append_child(&box.Node)
	mut containing := UsedValues{}
	containing.set_content_width(CSSPixels.new(200))
	mut values := UsedValues{}
	values.set_node(&box.NodeWithStyle, containing)
	assert values.content_width().to_double() == 50
}
