module html

import dom

fn test_input_length_constraints_follow_actual_user_edits_and_applicable_types() {
	mut document := parse_document('<input minlength=3 maxlength=5><input>')
	elements := document.query_selector_all('input') or { panic('Missing inputs') }
	mut model := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(elements.item(0)?) })
	model.set_value('ab')!
	assert !model.control.suffering_from_being_too_short()
	model.text_control.set_range_text_with_source('', 1, 2, .end, .ui)!
	assert model.control.suffering_from_being_too_short()
	model.text_control.set_range_text('a', 0, 1, .preserve)!
	assert model.control.suffering_from_being_too_short()
	mut copy := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(elements.item(1)?) })
	model.cloned(mut copy, false)
	assert copy.value_was_last_changed_by_user_edit()
	model.text_control.set_range_text('z', 0, 1, .preserve)!
	assert !model.control.suffering_from_being_too_short()
	model.text_control.set_range_text_with_source('123456', 0, 1, .end, .value_change)!
	assert model.control.suffering_from_being_too_long()
	model.set_type('number')
	assert !model.control.suffering_from_being_too_long()
	assert !model.control.suffering_from_being_too_short()
	model.reset_algorithm()
	assert !model.value_was_last_changed_by_user_edit()
}

fn test_textarea_length_constraints_preserve_noop_provenance_and_clear_on_reset() {
	mut document := parse_document('<textarea minlength=3 maxlength=5></textarea><textarea></textarea>')
	elements := document.query_selector_all('textarea') or { panic('Missing textareas') }
	mut model := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(elements.item(0)?) })
	model.set_value('ab')
	assert !model.control.suffering_from_being_too_short()
	model.text.set_range_text_with_source('', 1, 2, .end, .ui)!
	assert model.control.suffering_from_being_too_short()
	model.text.set_range_text('a', 0, 1, .preserve)!
	assert model.control.suffering_from_being_too_short()
	mut copy := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(elements.item(1)?) })
	model.cloned(mut copy, false)
	assert copy.value_was_last_changed_by_user_edit()
	model.set_value('a')
	assert !model.control.suffering_from_being_too_short()
	model.text.set_range_text_with_source('123456', 0, 1, .end, .value_change)!
	assert model.control.suffering_from_being_too_long()
	model.reset_algorithm()
	assert !model.value_was_last_changed_by_user_edit()
}
