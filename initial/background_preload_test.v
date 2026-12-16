module main

import css
import html
import layout

fn initial_background_preload_urls(markup string) []string {
	mut document := html.parse_document(markup)
	defer { document.finalize() }
	layout.prepare_initial_resource_styles(document, 320, 200)
	mut found := InitialBackgroundPreloads{limit: initial_image_preload_limit}
	collect_initial_background_preloads(document.as_node(), mut found)
	assert document.layout_root == unsafe { nil }
	return found.urls
}

fn test_initial_background_preloads_use_computed_cascade_and_skip_nonpainted_backgrounds() {
	urls := initial_background_preload_urls('<!doctype html><style>.gone{display:none}.contents{display:contents}.hidden{visibility:hidden}.visible{visibility:visible}#overridden{background-image:none!important}</style><div class="gone"><i style="background:url(https://background.test/hidden-subtree.svg)"></i></div><div class="contents" style="background:url(https://background.test/contents.svg)"><p style="background:url(https://background.test/first.svg)"></p></div><div class="hidden" style="background:url(https://background.test/hidden.svg)"><span class="visible" style="background:url(https://background.test/second.svg)"></span></div><p id="overridden" style="background:url(https://background.test/overridden.svg)"></p>')
	assert urls == ['https://background.test/first.svg', 'https://background.test/second.svg']
}

fn test_initial_background_preloads_deduplicate_and_bound_speculative_work() {
	mut markup := '<!doctype html>'
	for index in 0 .. initial_image_preload_limit + 3 {
		markup += '<div style="background:url(https://background.test/${index}.svg),url(https://background.test/${index}.svg)"></div>'
	}
	urls := initial_background_preload_urls(markup)
	assert urls.len == initial_image_preload_limit
	assert urls[0] == 'https://background.test/0.svg'
	assert urls.last() == 'https://background.test/${initial_image_preload_limit - 1}.svg'
}

fn test_initial_background_preloads_leave_gradients_image_sets_and_local_urls_to_paint() {
	urls := initial_background_preload_urls('<!doctype html><div style="background-image:linear-gradient(red,blue),url(data:image/png;base64,AA==),url(file:///tmp/background.svg)"></div><p style="background-image:image-set(url(https://background.test/set.svg) 1x)"></p>')
	assert urls.len == 0
}

fn test_hacker_news_background_discovery_during_font_selection() {
	assert early_hacker_news_background('https://news.ycombinator.com/')
	assert early_hacker_news_background('https://news.ycombinator.com/item?id=123')
	assert !early_hacker_news_background('https://news.ycombinator.com.example.org/')
	first := 'https://background.test/vote.svg'
	mut document := html.parse_document('<html><head><style>.vote{background:url(${first})}</style></head><body><table><tr><td><div hidden class="vote"></div><div class="vote"></div></td></tr></table><div style="background:url(https://background.test/later.svg)"></div></body></html>')
	defer { document.finalize() }
	assert document.in_quirks_mode()
	app := &BrowserApp{
		document: document
		resource_cache: {first: PreloadedResource{url: first}}
	}
	mut visit := InitialBackgroundStyleVisit{
		app: app
		follow_quirks_body: true
		next: document.document_element() or { panic('document has no root') }
		found: InitialBackgroundPreloads{limit: 1}
	}
	layout.prepare_initial_document_fonts(document,
		visitor: css.StyleUpdateVisitor{context: voidptr(&visit), visit: initial_background_style_visit})
	assert document.layout_root == unsafe { nil }
	assert visit.resume != unsafe { nil }
	assert visit.found.urls == [first]
	mut found := InitialBackgroundPreloads{limit: 4}
	collect_initial_background_preloads(document.as_node(), mut found)
	assert found.urls == [first, 'https://background.test/later.svg']
}

fn test_background_discovery_resumes_after_the_early_style_prefix() {
	first := 'https://background.test/first.svg'
	last := 'https://background.test/last.svg'
	mut markup := '<!doctype html><div style="display:none"><span style="background:url(https://background.test/hidden.svg)"></span></div>'
	markup += '<div style="background:url(${first})"></div>'
	markup += '<span></span>'.repeat(initial_style_background_visit_limit)
	markup += '<div style="background:url(${first}),url(${last})"></div>'
	mut document := html.parse_document(markup)
	defer { document.finalize() }
	app := &BrowserApp{
		document: document
		resource_cache: {first: PreloadedResource{url: first}, last: PreloadedResource{url: last}}
	}
	mut visit := InitialBackgroundStyleVisit{
		app: app
		next: document.document_element() or { panic('document has no root') }
		found: InitialBackgroundPreloads{limit: 4}
	}
	layout.prepare_initial_resource_styles(document, 320, 200,
		visitor: css.StyleUpdateVisitor{context: voidptr(&visit), visit: initial_background_style_visit})
	assert visit.found.urls == [first]
	assert visit.visited == initial_style_background_visit_limit
	assert visit.next != unsafe { nil }
	assert document.layout_root == unsafe { nil }
	for visit.next != unsafe { nil } {
		visit.collect_next(visit.next)
	}
	mut expected := InitialBackgroundPreloads{limit: 4}
	collect_initial_background_preloads(document.as_node(), mut expected)
	assert visit.found.urls == [first, last]
	assert visit.found.urls == expected.urls
}
