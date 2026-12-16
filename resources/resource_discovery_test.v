module main

import css

fn test_scripted_resource_discovery_preserves_dom_base_and_noscript_without_building_unused_sheets() {
	loaded := LoadedPage{url:'https://discovery.test/page',markup:'<!doctype html><base href="/assets/"><style id="sheet">img{display:none}</style><noscript><img src="inert.png"></noscript><img src="content.png"><svg><style id="svg-sheet">path{fill:red}</style></svg>'}
	mut document := parse_page_preload_document(loaded,true)
	defer { document.finalize() }
	assert document.base_url().serialize() == 'https://discovery.test/assets/'
	assert document.is_scripting_enabled_by_embedder()
	for id in ['sheet','svg-sheet'] {
		element := document.get_element_by_id(id) or { panic('missing style element') }
		assert element.as_node().text_content() or { '' } != ''
		style := element.style_element_base() or { panic('missing style model') }
		assert style.sheet() == unsafe { nil }
	}
	assert document_preload_resource_urls(document,document.base_url().serialize()) == ['https://discovery.test/assets/content.png']
}

fn test_non_scripted_resource_discovery_keeps_styles_for_hidden_image_planning() {
	loaded := LoadedPage{url:'https://discovery.test/page',markup:'<!doctype html><style id="sheet">#hidden{display:none}</style><img id="hidden" src="hidden.png"><img src="content.png">'}
	mut document := parse_page_preload_document(loaded,false)
	defer { document.finalize() }
	element := document.get_element_by_id('sheet') or { panic('missing style element') }
	assert element.style_element_base()?.sheet() != unsafe { nil }
	css.sync_document_style_elements(document)
	foreground,background := partition_nonrendered_image_preloads(document,document.base_url().serialize(),document_preload_resource_urls(document,document.base_url().serialize()))
	assert foreground == ['https://discovery.test/content.png']
	assert background == ['https://discovery.test/hidden.png']
}

fn test_file_preload_discovery_preserves_remote_styles_scripts_and_local_set_selection() {
	loaded := LoadedPage{
		url: 'file:///saved/chat.html'
		markup: '<!doctype html>
			<link rel="stylesheet" title="main" href="local.css">
			<link rel="alternate stylesheet" title="other" href="https://cdn.test/other.css">
			<link rel="alternate stylesheet" title="main" href="https://cdn.test/main.css">
			<link rel="preload" as="style" href="assets/theme.css">
			<link rel="preload" as="style" href="HTTPS://cdn.test/later.css">
			<script src="local.js"></script><script src="http://cdn.test/run.js"></script>'
	}
	mut document := parse_page_preload_document(loaded, true)
	defer { document.finalize() }
	assert document_preload_resource_urls(document, document.base_url().serialize()) == [
		'https://cdn.test/main.css', 'https://cdn.test/later.css', 'http://cdn.test/run.js']
	// The effective base, not the navigation URL, determines where relative links go.
	assert document_preload_resource_urls(document, 'https://base.test/a/') == [
		'https://base.test/a/local.css', 'https://cdn.test/main.css', 'https://base.test/a/assets/theme.css',
		'https://cdn.test/later.css', 'https://base.test/a/local.js', 'http://cdn.test/run.js']
}
