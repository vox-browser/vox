module main

import css
import dom
import html
import json2

fn test_capture_audit_input_observes_live_value_without_materializing_models() {
	mut document := html.parse_document('<input id="edit" value="initial"><input id="cold" value="cold">')
	defer { document.finalize() }
	css.install_document_selector_query_hook(document)
	edit := document.get_element_by_id('edit') or { panic('edit') }
	cold := document.get_element_by_id('cold') or { panic('cold') }
	edit_input := unsafe { &dom.HTMLInputElement(edit) }
	cold_input := unsafe { &dom.HTMLInputElement(cold) }
	assert capture_audit_input(cold, true) == none
	assert cold_input.input_element_model_ == unsafe { nil }
	mut model := html.HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(edit) })
	model.set_value('ma')!
	model.text_control.set_selection_start_binding(u32(1))!
	model.text_control.set_selection_end_binding(u32(2))!
	before := edit_input.input_element_model_
	assert capture_audit_input(edit, false) == none
	state := capture_audit_input(edit, true) or { panic('existing input') }
	assert state.value == 'ma' && edit.get_attribute_value('value') == 'initial'
	assert state.selection_start or { u32(99) } == 1
	assert state.selection_end or { u32(99) } == 2
	assert edit_input.input_element_model_ == before && cold_input.input_element_model_ == unsafe { nil }
	mut app := BrowserApp{ document: document }
	audit := app.collect_capture_audit(CaptureAuditConfig{ selectors: [CaptureAuditSelector{ name: 'edit', selector: '#edit', input_state: true }] })!
	decoded := json2.decode[CaptureAudit](json2.encode(audit))!
	assert (decoded.selections[0].elements[0].input or { panic('input snapshot') }).value == 'ma'
}

fn test_capture_audit_textarea_observes_value_and_utf16_selection_without_materializing_models() {
	mut document := html.parse_document('<textarea id="edit">initial</textarea><textarea id="cold">cold</textarea>')
	defer { document.finalize() }
	css.install_document_selector_query_hook(document)
	edit := document.get_element_by_id('edit') or { panic('edit') }
	cold := document.get_element_by_id('cold') or { panic('cold') }
	edit_textarea := unsafe { &dom.HTMLTextAreaElement(edit) }
	cold_textarea := unsafe { &dom.HTMLTextAreaElement(cold) }
	assert capture_audit_input(cold, true) == none
	assert cold_textarea.text_area_element_model_ == unsafe { nil }
	mut model := html.HTMLTextAreaElementModel.create(edit_textarea)
	model.set_value('A🙂B\r\nC')
	model.text.set_selection_start_binding(u32(1))!
	model.text.set_selection_end_binding(u32(3))!
	before := edit_textarea.text_area_element_model_
	assert capture_audit_input(edit, false) == none
	state := capture_audit_input(edit, true) or { panic('existing textarea') }
	assert state.value == 'A🙂B\nC'
	assert model.default_value() == 'initial'
	assert state.selection_start or { u32(99) } == 1
	assert state.selection_end or { u32(99) } == 3
	assert edit_textarea.text_area_element_model_ == before
	assert cold_textarea.text_area_element_model_ == unsafe { nil }
	mut app := BrowserApp{document: document}
	audit := app.collect_capture_audit(CaptureAuditConfig{selectors: [
		CaptureAuditSelector{name: 'edit', selector: 'textarea', input_state: true},
	]})!
	decoded := json2.decode[CaptureAudit](json2.encode(audit))!
	elements := decoded.selections[0].elements
	snapshot := elements[0].input or { panic('textarea snapshot') }
	assert snapshot == state
	assert elements[1].input == none
	assert cold_textarea.text_area_element_model_ == unsafe { nil }
}
