module main

import browserjs
import css
import dom
import layout

fn discussion_fixture(count int, url string) &dom.Document {
	rows := '<tr class="athing comtr"><td>Comment</td></tr>'.repeat(count)
	return parse_browser_navigation_document('<style>td{height:140px}.noshow{display:none}</style><table class="comment-tree"><tr class="athing comtr noshow"><td>hidden</td></tr>${rows}<tr id="end" class="athing comtr"><td>Last</td></tr></table>',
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
	_ = layout.layout_document_typed_in_viewport(document, 1024, 2000)
	assert document.initial_row_boundary() != unsafe { nil }
	assert !layout.initial_rows_cover_viewport(document)
}

fn test_discussion_discovery_keeps_styles_and_rejects_late_policy_and_styles() {
	prefix := '<html><head><link rel="stylesheet" href="news.css"></head><body>'
	body := '<tr><td><span>comment</span><br></td></tr>'.repeat(14000)
	loaded := LoadedPage{ url: 'https://news.ycombinator.com/item?id=1', content_type: 'text/html; charset=UTF-8', markup: prefix + body + '</body><script src="hn.js"></script></html>' }
	plan := discussion_stylesheet_preloads(loaded) or { panic('expected head discovery') }
	assert plan.document_url == ''
	assert plan.cosmetic_tokens.len == 0
	assert plan.urls == ['https://news.ycombinator.com/news.css']
	assert plan.types[plan.urls[0]] == 'stylesheet'
	for tag in ['<LiNk rel=stylesheet href=b.css>', '<bASE href="/">', '<MetA http-equiv="refresh">',
		'<STYLE title="other">'] {
		assert discussion_head_end(prefix + body + tag) == none
	}
	assert discussion_head_end('<html><body>Here') == none
	assert discussion_stylesheet_preloads(LoadedPage{ ...loaded, url: 'https://example.com/item?id=1' }) == none
}

fn test_discussion_numbered_names_preserve_first_owner_and_attributes() {
	$if !darwin && !linux {
		return
	}
	url := 'https://news.ycombinator.com/item?id=1'
	mut document := parse_browser_navigation_document('<table><tr id="123"><td><a id="up_123" href="vote?id=123&amp;how=up">up</a><span id="unv_123" class="reply">votes</span><a id="123">duplicate</a></td></tr></table><a id="link">named</a><a id="up_">prefix</a><a id="up_next">next</a>', dom.URL{ value: url }, none)
	mut runtime := browserjs.Runtime.create()
	defer {
		runtime.close()
		document.finalize()
	}
	row := document.get_element_by_id('123') or { panic('row') }
	assert !CompactInitialElementPolicy.lazy_numbered_ids.seeds(row)
	assert CompactInitialElementPolicy.roots_and_ids.seeds(row)
	up := document.get_element_by_id('up_123') or { panic('up') }
	assert !CompactInitialElementPolicy.lazy_numbered_ids.seeds(up)
	assert CompactInitialElementPolicy.roots_and_ids.seeds(up)
	for id in ['up_', 'up_next'] {
		other := document.get_element_by_id(id) or { panic('other') }
		assert CompactInitialElementPolicy.lazy_numbered_ids.seeds(other)
	}
	mut messages := []string{}
	run_document_javascript(document, url, [r'
	const tr=window["123"], vote=window.unv_123;
	if(!tr || tr.localName!=="tr" || tr!==document.getElementById("123"))throw Error("first id");
	if(vote.className!=="reply" || vote.textContent!=="votes" || vote!==tr.querySelector("span"))throw Error("vote");
	if(window.up_123!==document.getElementById("up_123") || up_123.getAttribute("href")!=="vote?id=123&how=up")throw Error("up");
	up_123.setAttribute("title","edited");
	if(link!==document.querySelector("#link"))throw Error("ordinary name");
	vote.textContent="edited";
	console.log("passed");
	'], runtime, mut messages)
	assert messages == ['passed']
	vote := document.get_element_by_id('unv_123') or { panic('vote') }
	assert vote.as_node().text_content()? == 'edited'
	assert up.get_attribute_value('title') == 'edited'
}

fn test_discussion_short_comments_expand_before_eager_fallback() {
	mut document := discussion_fixture(300, 'https://news.ycombinator.com/item?id=1')
	defer { document.finalize() }
	mut app := BrowserApp{ document: document, native_paint_expected: true }
	app.prepare_discussion_viewport(1024, 768)
	_ = layout.layout_document_typed_in_viewport(document, 1024, 1600)
	assert !layout.initial_rows_cover_viewport(document)
	assert app.extend_discussion_viewport(1600)
	_ = layout.layout_document_typed_in_viewport(document, 1024, 1600)
	assert layout.initial_rows_cover_viewport(document)
	assert !app.extend_discussion_viewport(1600)
	last := document.get_element_by_id('end') or { panic('last row') }
	assert last.as_node().layout_node() == none
}

fn test_discussion_repeated_classes_keep_cookie_detection_and_late_changes() {
	mut document := parse_browser_navigation_document('<div class="reply">ordinary</div><div class="reply" aria-label="cookie banner">Cookies<button>Accept</button></div><div class="cookie-banner">placeholder</div><div class="cookie-banner">We use cookies<button>Accept</button></div><div class="reply" id="onetrust-banner-sdk"></div>', dom.URL{ value: 'https://news.ycombinator.com/item?id=1' }, none)
	defer { document.finalize() }
	mut cache := BrowserCookieSurveyCache{}
	assert cache.apply(document) == 3
	assert cache.text_sensitive
	assert cache.apply(document) == 0
	rows := css.query_selector_all(document.as_node(), 'div')
	assert !rows[0].has_attribute('data-vox-cookie-blocked')
	mut first := rows[0]
	first.set_attribute_value('class', 'cc-window')
	assert cache.apply(document) == 1
	assert first.has_attribute('data-vox-cookie-blocked')
}

fn test_discussion_bound_bootstrap_uses_original_keys_and_parent_indexes() {
	url := 'https://news.ycombinator.com/item?id=2'
	mut document := parse_browser_navigation_document('<table id="hnmain"><tr id="321"><td><a id="unv_321">link</a><span id="keep">named</span></td></tr></table>', dom.URL{ value: url }, none)
	defer { document.finalize() }
	policy := CompactInitialElementPolicy.lazy_numbered_ids
	mut binding := CompactElementQueryBinding{document: document, runtime: unsafe { nil }}
	binding.seed_initial_owners(css.query_selector_all(document.as_node(), '*'), policy)
	before := compact_initial_state_text(document, url, [], policy)
	expected := before.text.clone()
	before.workspace.finish()
	after := binding.initial_state_text(url, [])
	assert after.text == expected
	after.workspace.finish()
}
