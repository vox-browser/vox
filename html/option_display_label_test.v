module html

import dom

fn option_display_label_find(node &dom.Node, local_name string) ?&dom.Element {
	if element := node.as_element() {
		if element.local_name() == local_name {
			return element
		}
	}
	for child in node.children_as_vector() {
		if element := option_display_label_find(child, local_name) {
			return element
		}
	}
	return none
}

fn option_display_label_select(markup string) (&dom.Document, &dom.HTMLSelectElement) {
	document := parse_document(markup)
	select_element := option_display_label_find(unsafe { &dom.Node(document) }, 'select') or {
		panic('missing select')
	}
	return document, unsafe { &dom.HTMLSelectElement(select_element) }
}

// The label getter reflects an empty attribute, while the rendered label of
// an option falls back to its text.
fn test_empty_label_attribute_displays_option_text_but_reflects_empty_label() {
	_, select_control := option_display_label_select('<select><option label="" selected> Empty  label </option><option label="Named">text</option><option>Plain</option></select>')
	html_select_element_update_selectedness(select_control)
	options := html_select_element_list_of_options(select_control)
	assert options.len == 3
	assert html_option_element_label(options[0]) == ''
	assert html_option_element_display_label(options[0]) == 'Empty label'
	assert html_option_element_label(options[1]) == 'Named'
	assert html_option_element_display_label(options[1]) == 'Named'
	assert html_option_element_label(options[2]) == 'Plain'
	assert html_option_element_display_label(options[2]) == 'Plain'
}

fn test_select_button_and_picker_items_use_display_label_for_empty_labels() {
	_, select_control := option_display_label_select('<select><option label="" selected>Shown text</option><optgroup label="Group"><option label="">Grouped text</option></optgroup></select>')
	html_select_element_update_selectedness(select_control)
	mut model := HTMLSelectElementModel.create(select_control)
	model.form_associated_element_was_inserted()
	inner := model.inner_text_element_ or { panic('missing inner text') }
	assert inner.as_node().child_text_content() == 'Shown text'

	items := html_select_element_visible_picker_items(select_control)
	assert items.len == 2
	first := items[0] as SelectItemOption
	assert first.label == 'Shown text'
	group := items[1] as SelectItemOptionGroup
	assert group.items.len == 1
	assert group.items[0].label == 'Grouped text'

	// Setting a non-empty label later replaces the displayed text.
	option := html_select_element_list_of_options(select_control)[0]
	mut option_element := option_dom_element(option)
	option_element.set_attribute_value('label', 'Relabelled')
	html_option_element_attribute_changed(option, 'label', '', 'Relabelled', none)
	assert inner.as_node().child_text_content() == 'Relabelled'
	option_element.set_attribute_value('label', '')
	html_option_element_attribute_changed(option, 'label', 'Relabelled', '', none)
	assert inner.as_node().child_text_content() == 'Shown text'
}
