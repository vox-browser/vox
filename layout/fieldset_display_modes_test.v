module layout

import css
import dom

fn test_non_flex_non_grid_fieldset_uses_flow_root_layout() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	element := document.create_element('fieldset')!
	for display in ['block', 'inline', 'table', 'inline-table', 'ruby', '-webkit-box', '-webkit-inline-box'] {
		mut style := css.ComputedProperties.new()
		style.set_property_without_modifying_flags(.display, &dom.StyleValue{css_text: display})
		original := style.display()
		box := FieldSetBox.new(document, element, style)
		assert box.display().is_flow_root_inside(), display
		assert box.display().is_inline_outside() == original.is_inline_outside(), display
		assert style.display() == original
		assert style.take_properties_for_fieldset_content_box().display().is_flow_root_inside()
	}
	for display in ['flex', 'inline-flex', 'grid', 'inline-grid'] {
		mut style := css.ComputedProperties.new()
		style.set_property_without_modifying_flags(.display, &dom.StyleValue{css_text: display})
		box := FieldSetBox.new(document, element, style)
		assert box.display() == style.display(), display
	}
}
