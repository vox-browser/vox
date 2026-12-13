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
	walks := document.style_invalidation_counters().has_ancestor_walk_invocations
	for input in ['c', 'a', 'p'] {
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
