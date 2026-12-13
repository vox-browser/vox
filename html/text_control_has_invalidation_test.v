module html

import css
import dom
import os

// Typing into a textarea edits a text node in its user-agent shadow tree. No
// selector outside that tree can see the text, so a keystroke must not walk
// the :has() anchors above the textarea: ChatGPT restyled its whole page on
// every keystroke. The edit invalidates only the host's value-dependent
// states that changed, so :has() rules over those states (ChatGPT's use
// :placeholder-shown) are not walked either, and the page's rules keep
// matching.
fn test_typing_does_not_walk_has_anchors_from_the_editor() {
	mut document := parse_document('<!doctype html><body class="page"><form class="f"><textarea placeholder="Ask"></textarea><i class="marker">m</i></form><p class="other">x</p></body>')
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	css.add_document_author_style_sheet(document, '.page:has(.f) .other{color:red} .f:has(textarea) .marker{color:green} .f:has(textarea:placeholder-shown) i{font-style:normal} .page:has(textarea:user-invalid) p{color:blue}')
	css.css_style_computer_for(document)
	element := document.query_selector('textarea') or { panic('textarea') }
	mut model := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(element) })
	model.create_shadow_tree_if_needed()
	other := document.query_selector('.other') or { panic('other') }
	marker := document.query_selector('.marker') or { panic('marker') }
	document.update_style()
	assert css.computed_value_for(other, .color) or { '' } == 'rgb(255, 0, 0)'
	// The first keystroke hides the placeholder, a state a :has() rule reads.
	model.text.handle_insert('insertText', 'c')!
	document.update_style()
	walks := document.style_invalidation_counters().has_ancestor_walk_invocations
	for input in ['a', 'p'] {
		model.text.handle_insert('insertText', input)!
		document.update_style()
	}
	model.text.handle_delete('deleteContentBackward')!
	document.update_style()
	assert model.value() == 'ca'
	if os.getenv('VOX_RETAIN_TEXT_NODE_EDIT_INVALIDATION') == '' {
		assert document.style_invalidation_counters().has_ancestor_walk_invocations == walks
	}
	assert css.computed_value_for(other, .color) or { '' } == 'rgb(255, 0, 0)'
	assert css.computed_value_for(marker, .color) or { '' } == 'rgb(0, 128, 0)'
}

// :placeholder-shown follows the control's current value, which the user
// edits, rather than the textarea's default value or the input's value
// attribute; :has() rules over it update with it.
fn test_placeholder_shown_follows_the_edited_value() {
	mut document := parse_document('<!doctype html><body><form class="f"><textarea placeholder="Ask"></textarea><input placeholder="Name"><i class="marker">m</i></form></body>')
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{})
	css.add_document_author_style_sheet(document, 'textarea,input{color:blue} textarea:placeholder-shown,input:placeholder-shown{color:green} .f:has(textarea:placeholder-shown) .marker{color:red}')
	css.css_style_computer_for(document)
	textarea := document.query_selector('textarea') or { panic('textarea') }
	input := document.query_selector('input') or { panic('input') }
	marker := document.query_selector('.marker') or { panic('marker') }
	mut area := HTMLTextAreaElementModel.create(unsafe { &dom.HTMLTextAreaElement(textarea) })
	area.create_shadow_tree_if_needed()
	mut field := HTMLInputElementModel.create(unsafe { &dom.HTMLInputElement(input) })
	document.update_style()
	color := fn (element &dom.Element) string {
		return css.computed_value_for(element, .color) or { '' }
	}
	assert color(textarea) == 'rgb(0, 128, 0)'
	assert color(input) == 'rgb(0, 128, 0)'
	assert color(marker) == 'rgb(255, 0, 0)'
	area.text.handle_insert('insertText', 'c')!
	field.set_value('x')!
	document.update_style()
	if os.getenv('VOX_RETAIN_ATTRIBUTE_PLACEHOLDER_SHOWN') == '' {
		assert color(textarea) == 'rgb(0, 0, 255)'
		assert color(input) == 'rgb(0, 0, 255)'
		assert color(marker) == 'rgb(0, 0, 0)'
	}
	area.text.handle_delete('deleteContentBackward')!
	field.set_value('')!
	document.update_style()
	assert color(textarea) == 'rgb(0, 128, 0)'
	assert color(input) == 'rgb(0, 128, 0)'
	assert color(marker) == 'rgb(255, 0, 0)'
}
