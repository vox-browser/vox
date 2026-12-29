module html

import dom

fn test_script_sets_internal_caret_without_exposing_selection_bindings() {
	for kind in ['email', 'number'] {
		document := parse_document('<input id="control" type="${kind}">')
		element := document.get_element_by_id('control') or { panic('missing input') }
		mut model := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(element) })
		model.set_value('123')!
		assert model.text_control.selection_start_binding() == none
		assert model.text_control.selection_start() == 3
		model.text_control.set_the_selection_range(1, 1, .none, .ui)
		model.set_value('123')!
		assert model.text_control.selection_start() == 1
		model.set_value('4567')!
		assert model.text_control.selection_start() == 4
		assert model.text_control.selection_end() == 4
		assert model.text_control.selection_end_binding() == none
	}
}
