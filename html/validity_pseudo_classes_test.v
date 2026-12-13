module html

import css
import dom
import os

fn validity_color(element &dom.Element) string {
	return css.computed_value_for(element, .color) or { '' }
}

// Form controls match :valid and :invalid from their model's constraint
// flags, once the model exists (layout creates it after the first style
// pass), and :user-invalid only after a user edit.
fn test_validity_pseudo_classes_follow_the_control_models() {
	if os.getenv('VOX_RETAIN_UNMATCHED_VALIDITY_PSEUDO_CLASSES') != '' { return }
	mut document := parse_document('<!doctype html><body><form><input required><textarea required></textarea><select required><option value="">pick</option><option value="a">a</option></select><input id="plain"></form></body>')
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	css.add_document_author_style_sheet(document, 'input,textarea,select{color:black} :valid{color:green} :invalid{color:red} textarea:user-invalid{color:blue}')
	css.css_style_computer_for(document)
	input := document.query_selector('input') or { panic('input') }
	plain := document.query_selector('#plain') or { panic('plain') }
	textarea := document.query_selector('textarea') or { panic('textarea') }
	select_element := document.query_selector('select') or { panic('select') }
	document.update_style()
	// No model yet: neither pseudo-class matches.
	assert validity_color(input) == 'rgb(0, 0, 0)'
	mut field := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(input) })
	_ = HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(plain) })
	mut area := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(textarea) })
	area.create_shadow_tree_if_needed()
	mut list := HTMLSelectElementModel.create(unsafe { &dom.HTMLSelectElement(select_element) })
	list.update_validity()
	document.update_style()
	assert validity_color(input) == 'rgb(255, 0, 0)'
	assert validity_color(plain) == 'rgb(0, 128, 0)'
	assert validity_color(textarea) == 'rgb(255, 0, 0)'
	assert validity_color(select_element) == 'rgb(255, 0, 0)'
	field.set_value('x')!
	area.text.handle_insert('insertText', 'c')!
	document.update_style()
	assert validity_color(input) == 'rgb(0, 128, 0)'
	assert validity_color(textarea) == 'rgb(0, 128, 0)'
	// Emptied by the user: invalid, and now also user-invalid.
	area.text.handle_delete('deleteContentBackward')!
	area.set_user_validity(true)
	document.update_style()
	assert validity_color(textarea) == 'rgb(0, 0, 255)'
}

// A form matches :invalid while a control it owns is invalid and a fieldset
// while a descendant control is; both match :valid otherwise.
fn test_forms_and_fieldsets_match_from_their_controls() {
	if os.getenv('VOX_RETAIN_UNMATCHED_VALIDITY_PSEUDO_CLASSES') != '' { return }
	mut document := parse_document('<!doctype html><body><form id="f"><fieldset id="a"><textarea required></textarea></fieldset><fieldset id="b"><textarea></textarea></fieldset></form><form id="empty"></form></body>')
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	css.add_document_author_style_sheet(document, 'form,fieldset{color:black} form:valid,fieldset:valid{color:green} form:invalid,fieldset:invalid{color:red}')
	css.css_style_computer_for(document)
	form := document.query_selector('#f') or { panic('form') }
	empty := document.query_selector('#empty') or { panic('empty') }
	first := document.query_selector('#a') or { panic('a') }
	second := document.query_selector('#b') or { panic('b') }
	required := document.query_selector('#a textarea') or { panic('required') }
	other := document.query_selector('#b textarea') or { panic('other') }
	mut model := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(required) })
	model.create_shadow_tree_if_needed()
	_ = HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(other) })
	document.update_style()
	assert validity_color(form) == 'rgb(255, 0, 0)'
	assert validity_color(first) == 'rgb(255, 0, 0)'
	assert validity_color(second) == 'rgb(0, 128, 0)'
	assert validity_color(empty) == 'rgb(0, 128, 0)'
	model.text.handle_insert('insertText', 'x')!
	document.update_style()
	assert validity_color(form) == 'rgb(0, 128, 0)'
	assert validity_color(first) == 'rgb(0, 128, 0)'
}
