module html

import dom
import page

fn srcdoc_utf8_model() &NavigableModel {
	mut owner := page.Page.create(1) or { panic(err) }
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/start'})
	document.set_origin(document.url.origin())
	document.set_page(unsafe { &dom.Page(owner) })
	document.populate_with_html_head_and_body() or { panic(err) }
	window := WindowModel.create_top_level(document, none, 'srcdoc-utf8') or { panic(err) }
	model := window.navigable_model()
	owner.set_local_root_navigable(model.host_navigable()) or { panic(err) }
	return model
}

const srcdoc_utf8_text = 'café ✓ 日本'

// The meta charset disagrees with the actual UTF-8 bytes of the resource.
const srcdoc_utf8_markup = '<!doctype html><html><head><meta charset="windows-1252"></head><body><p id="text">${srcdoc_utf8_text}</p></body></html>'

fn srcdoc_utf8_response_content_type() string {
	model := srcdoc_utf8_model()
	state := &DocumentState{
		resource: srcdoc_utf8_markup
	}
	entry := &SessionHistoryEntry{
		url: dom.URL{ value: 'about:srcdoc' }
		document_state: state
	}
	params := create_navigation_params_from_a_srcdoc_resource(entry, model, TargetSnapshotParams{}, .none, none) or {
		panic(err)
	}
	body := params.response.fetch_response_body() or { panic('missing srcdoc body') }
	assert body.bytes() == srcdoc_utf8_markup.bytes()
	return params.response.header_list.get('Content-Type') or { panic('missing Content-Type') }
}

// Load the bytes through the DOM document loader, which applies the HTML
// encoding sniffing algorithm with the response's charset.
fn srcdoc_utf8_load_text(content_type string) string {
	associated := parse_document('<!doctype html>')
	body := srcdoc_utf8_markup.bytes()
	mut document := dom.load_document(&dom.NavigationParams{
		response_mime_type:         content_type
		response_body:              body
		response_url:               dom.URL{ value: 'about:srcdoc' }
		html_fragment_parsing_hook: associated.html_fragment_parsing_hook()
	}, body) or { panic('HTML load failed') }
	document.set_ready_to_run_scripts()
	text := document.get_element_by_id('text') or { panic('missing paragraph') }
	return text.as_node().text_content() or { '' }
}

// The srcdoc resource is already UTF-8, so its response declares that charset
// and the meta prescan cannot reinterpret the bytes.
fn test_srcdoc_response_declares_utf8_so_a_conflicting_meta_charset_is_ignored() {
	content_type := srcdoc_utf8_response_content_type()
	assert content_type == 'text/html;charset=utf-8'
	assert srcdoc_utf8_load_text(content_type) == srcdoc_utf8_text
}

// Control: the previous bare text/html header leaves the encoding to sniffing,
// and the meta charset decodes the same bytes as windows-1252.
fn test_bare_html_content_type_lets_the_meta_charset_reinterpret_srcdoc_bytes() {
	content := srcdoc_utf8_load_text('text/html')
	assert content != srcdoc_utf8_text
	assert content.starts_with('cafÃ© ')
}
