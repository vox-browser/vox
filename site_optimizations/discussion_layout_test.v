module main

import css
import dom
import layout

fn discussion_fixture(count int, url string) &dom.Document {
	rows := '<tr class="athing comtr"><td>Comment</td></tr>'.repeat(count)
	return parse_browser_navigation_document('<style>td{height:60px}.noshow{display:none}</style><table class="comment-tree"><tr class="athing comtr noshow"><td>hidden</td></tr>${rows}<tr id="end" class="athing comtr"><td>Last</td></tr></table>',
		dom.URL{ value: url }, none)
}

fn test_discussion_viewport_retains_dom_and_completes_on_next_frame_or_geometry_read() {
	for query in [false, true] {
		mut document := discussion_fixture(300, 'https://news.ycombinator.com/item?id=1')
		defer { document.finalize() }
		mut app := BrowserApp{ document: document, native_paint_expected: true }
		app.prepare_discussion_viewport(1024, 768)
		assert document.initial_row_boundary() != unsafe { nil }
		assert css.query_selector_all(document.as_node(), 'tr.comtr').len == 302
		last := document.get_element_by_id('end') or { panic('last row') }
		_ = layout.layout_document_typed_in_viewport(document, 1024, 768)
		assert layout.initial_rows_cover_viewport(document)
		assert last.as_node().layout_node() == none
		assert !document.resume_initial_rows()
		if query {
			document.update_layout(.element_get_client_rects)
		} else {
			assert document.did_paint_initial_rows()
			assert !document.did_paint_initial_rows()
			assert document.resume_initial_rows()
			document.update_layout(.html_event_loop_rendering_update)
		}
		assert document.initial_row_boundary() == unsafe { nil }
		assert last.as_node().layout_node() != none
		assert !document.resume_initial_rows()
		assert css.query_selector_all(document.as_node(), 'tr.comtr').len == 302
	}
}

fn test_discussion_viewport_requires_long_unscrolled_top_level_listing() {
	for address in ['https://example.org/item?id=1', 'https://news.ycombinator.com/item?id=1#end',
		'https://news.ycombinator.com/item?id=1'] {
		mut document := discussion_fixture(if address.ends_with('com/item?id=1') { 50 } else { 300 }, address)
		defer { document.finalize() }
		mut app := BrowserApp{ document: document, native_paint_expected: true }
		app.prepare_discussion_viewport(1024, 768)
		assert document.initial_row_boundary() == unsafe { nil }
	}
}

fn test_discussion_viewport_completes_before_jump_or_changed_tree() {
	for jump in [false, true] {
		mut document := discussion_fixture(300, 'https://news.ycombinator.com/item?id=1')
		defer { document.finalize() }
		mut app := BrowserApp{ document: document, native_paint_expected: true, viewport_height: 768 }
		app.prepare_discussion_viewport(1024, 768)
		_ = layout.layout_document_typed_in_viewport(document, 1024, 768)
		assert document.initial_row_boundary() != unsafe { nil }
		if jump {
			app.set_scroll_y(10000, 768 + app.chrome_height())
			assert app.scroll_y == 10000
			assert app.paint_commands_pending
			layout.release_paint_tree(app.paint_tree_storage)
		} else {
			document.bump_dom_tree_version()
			document.update_layout(.html_event_loop_rendering_update)
		}
		last := document.get_element_by_id('end') or { panic('last row') }
		assert last.as_node().layout_node() != none
		assert document.initial_row_boundary() == unsafe { nil }
	}
}

fn test_discussion_viewport_rejects_short_prefix_and_nonzero_start() {
	mut document := discussion_fixture(300, 'https://news.ycombinator.com/item?id=1')
	defer { document.finalize() }
	mut app := BrowserApp{ document: document, native_paint_expected: true, scroll_y: 100 }
	app.prepare_discussion_viewport(1024, 768)
	assert document.initial_row_boundary() == unsafe { nil }
	app.scroll_y = 0
	app.prepare_discussion_viewport(1024, 768)
	_ = layout.layout_document_typed_in_viewport(document, 1024, 1600)
	assert document.initial_row_boundary() != unsafe { nil }
	assert !layout.initial_rows_cover_viewport(document)
}
