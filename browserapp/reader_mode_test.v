module main

import dom
import html

fn reader_test_document(markup string) &dom.Document {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	html.parse_html_from_a_string(document, markup)
	return document
}

fn test_reader_extracts_the_main_article_and_drops_browser_chrome() {
	body := 'A readable paragraph with enough words. '.repeat(8)
	mut document := reader_test_document('<!doctype html><html><head><title>A long read</title></head><body><header><nav><a href="/">Home</a><a href="/about">About</a></nav></header><main><article><h1>A long read</h1><p>${body}</p><p>${body}</p><p>${body}</p></article><aside>Related links and advertisements</aside></main><footer>Copyright notice</footer></body></html>')
	defer { document.finalize() }
	article := extract_reader_article(document) or { panic('expected an article') }
	assert article.title == 'A long read'
	assert article.blocks.len >= 4
	assert article.blocks[0].kind == ReaderBlockKind.heading
	assert article.blocks[1].kind == ReaderBlockKind.paragraph
	assert article.blocks[1].text.starts_with('A readable paragraph')
	for block in article.blocks {
		assert !block.text.contains('Related links')
		assert !block.text.contains('Copyright')
	}
}

fn test_reader_reports_no_article_for_a_link_page() {
	mut document := reader_test_document('<!doctype html><html><body><nav><a href="/a">A</a><a href="/b">B</a></nav></body></html>')
	defer { document.finalize() }
	if _ := extract_reader_article(document) {
		assert false, 'a navigation list is not an article'
	}
}

fn test_reader_title_falls_back_to_the_first_heading() {
	body := 'Another readable paragraph with enough words. '.repeat(8)
	mut document := reader_test_document('<!doctype html><html><body><article><h2>Heading only</h2><p>${body}</p></article></body></html>')
	defer { document.finalize() }
	article := extract_reader_article(document) or { panic('expected an article') }
	assert article.title == 'Heading only'
}

fn test_reader_themes_have_distinct_readable_palettes() {
	light := reader_palette(.light)
	sepia := reader_palette(.sepia)
	dark := reader_palette(.dark)
	assert light.background != sepia.background && sepia.background != dark.background
	assert light.text != dark.text
	assert reader_line_height(20.0, .normal) > reader_line_height(20.0, .compact)
	assert reader_line_height(20.0, .relaxed) > reader_line_height(20.0, .normal)
}
