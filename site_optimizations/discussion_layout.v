module main

import css
import dom
import os

const eager_discussion_layout = os.getenv('VOX_EAGER_DISCUSSION_LAYOUT') == '1'
const discussion_layout_diagnostics = os.getenv('VOX_DISCUSSION_DIAGNOSTICS') == '1'

// HN renders a discussion as one column of nested tables. A full table
// measurement otherwise blocks the first frame on every comment's text.
// Only start at the top of a long, ordinary desktop discussion. The measured
// end of the prefix must also clear the viewport before it can be painted.
fn (mut app BrowserApp) prepare_discussion_viewport(width f64, height f64) {
	if eager_discussion_layout || app.document == unsafe { nil } || app.layout_tree_only
		|| app.document.layout_root != unsafe { nil } || app.document.initial_row_boundary() != unsafe { nil }
		|| app.scroll_y != 0 || app.history_scroll_restoration != none || width < 960
		|| height <= 0 || height > 1600 || !app.document_paints_natively() {
		return
	}
	address := app.document.url.serialize()
	if !is_hn_discussion(address) || address.contains('#') {
		return
	}
	table := css.query_selector(app.document.as_node(), 'table.comment-tree > tbody') or { return }
	// Estimate two screens at 128 CSS pixels per comment. The actual
	// geometry check below layout still requires two full screens.
	rows := int(height / (if retain_discussion_work { 16 } else { 64 })) + 1
	boundary := discussion_row_boundary(table, rows) or { return }
	app.document.defer_initial_rows_from(boundary)
	if discussion_layout_diagnostics {
		eprintln('Vox discussion: deferred offscreen rows after ${rows}')
	}
}

// Short replies may need more rows than the initial estimate. Retry the
// previous conservative prefix once before falling back to the entire table.
fn (mut app BrowserApp) extend_discussion_viewport(height f64) bool {
	if retain_discussion_work { return false }
	boundary := app.document.initial_row_boundary()
	if boundary == unsafe { nil } { return false }
	body := boundary.parent_element() or { return false }
	next := discussion_row_boundary(body, int(height / 16) + 1) or { return false }
	return app.document.extend_initial_rows_to(next)
}

fn discussion_row_boundary(body &dom.Element, minimum int) ?&dom.Node {
	mut count := 0
	mut visible := 0
	mut boundary := unsafe { &dom.Node(nil) }
	mut child := body.as_node().first_child()
	for {
		row := child or { break }
		child = row.next_sibling()
		if row.is_text() { continue }
		element := row.as_element() or { return none }
		if element.local_name() != 'tr' || !element.has_class('comtr') { return none }
		if visible == minimum && boundary == unsafe { nil } { boundary = unsafe { row } }
		if !element.has_class('noshow') { visible++ }
		count++
	}
	if count < 256 || boundary == unsafe { nil } { return none }
	return boundary
}
