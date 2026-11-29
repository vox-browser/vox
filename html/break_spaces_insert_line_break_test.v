module html

import dom
import editing

fn break_spaces_line_break_document(style string) (&dom.Document, &dom.Element) {
	mut document := parse_document('<!doctype html><body><div id="host" contenteditable style="${style}">ab</div></body>')
	// Resolved style, which selects the line break form, needs a browsing context.
	document.set_browsing_context(&dom.BrowsingContext{})
	install_document_fragment_parsing_hook(document)
	host := document.get_element_by_id('host') or { panic('missing host') }
	return document, host
}

fn break_spaces_line_break_at(mut document dom.Document, host &dom.Element, offset int) {
	text := host.as_node().first_child() or { panic('missing text') }
	selection_pointer := document.get_selection() or { panic('missing selection') }
	mut selection := unsafe { &dom.Selection(selection_pointer) }
	selection.set_base_and_extent(text, offset, text, offset) or { panic(err) }
	// The command action is the editing algorithm execCommand dispatches to.
	assert editing.command_insert_linebreak_action(mut document, '')
}

// Like pre-wrap, break-spaces preserves newlines, so insertLineBreak inserts a
// literal newline into the text instead of a <br>.
fn test_insert_line_break_in_break_spaces_text_inserts_a_newline() {
	mut document, host := break_spaces_line_break_document('white-space: break-spaces')
	break_spaces_line_break_at(mut document, host, 1)
	assert host.inner_html()! == 'a\nb'
	assert host.as_node().text_content()? == 'a\nb'
}

// pre-wrap already used the newline form; it stays unchanged.
fn test_insert_line_break_in_pre_wrap_text_still_inserts_a_newline() {
	mut document, host := break_spaces_line_break_document('white-space: pre-wrap')
	break_spaces_line_break_at(mut document, host, 1)
	assert host.inner_html()! == 'a\nb'
}
