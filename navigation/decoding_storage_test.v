module main

import dom
import encoding
import html
import platform

fn test_navigation_decoding_workspace_preserves_sniffing_boms_and_replacement() {
	for sample in [
		['<meta charset="utf-8"><p>日本語😀</p>', 'text/html'],
		['<p>plain</p>', 'text/html; charset=utf-8'],
		[[u8(0xef), 0xbb, 0xbf].bytestr() + '<p>BOM</p>', 'text/html; charset=windows-1252'],
		[[u8(0xef), 0xbb, 0xbf, 0xef, 0xbb, 0xbf, 0].bytestr() + '<p>第二个😀</p>', 'text/html'],
		[[u8(0xff), 0xfe, 0x41, 0, 0x3d, 0xd8, 0, 0xde].bytestr(), 'text/html; charset=utf-8'],
		[[u8(0xfe), 0xff, 0, 0x41].bytestr(), 'text/html'],
		['<meta charset="windows-1252">' + [u8(0x80), 0xe9].bytestr(), 'text/html'],
		[[u8(0x61), 0xc0, 0xaf, 0xff, 0x62].bytestr(), 'text/html; charset=utf-8'],
		[[u8(0xef), 0xbb, 0xbf, 0xed, 0xa0, 0x80, 0xe1, 0x80, `A`, 0xf0, 0x9f].bytestr(), 'text/html'],
		['', 'text/html'],
	] {
		transport := if sample[1].contains('charset=') { ?string(sample[1].all_after('charset=')) } else { none }
		expected_encoding := html.run_html_encoding_sniffing_algorithm(sample[0].bytes(), transport)
		decoder := encoding.TextDecoder.construct(expected_encoding, encoding.TextDecoderOptions{})!
		expected := decoder.decode(sample[0].bytes(), encoding.TextDecodeOptions{})!
		actual, encoding_name := decode_browser_navigation_response(sample[0], sample[1])
		mut reuse := platform.begin_thread_scratch('reuse decoded text workspace')
		_ = []u8{len: 65536, init: 0xa5}
		reuse.finish()
		assert actual == expected
		assert encoding_name == expected_encoding
	}
}

fn test_navigation_text_keeps_only_owned_output_after_decoding() {
	body := '<meta charset="utf-8">' + '<p>日本語😀 retained text</p>'.repeat(4096)
	before := platform.thread_arena_usage().used
	markup, encoding_name := decode_browser_navigation_response(body, 'text/html')
	after := platform.thread_arena_usage().used
	assert markup == body
	assert encoding_name.to_lower() == 'utf-8'
	$if prealloc { assert after - before < markup.len + 4096 }
}

// Keep the optional encoding wrapped across the tuple return. FastC otherwise
// exposes string bytes as an option, which crashes HTTP resource preloading.
fn test_navigation_input_keeps_the_optional_response_encoding() {
    for url in ['http://example.test/', 'https://example.test/'] {
        markup, charset := loaded_browser_navigation_input(LoadedPage{
            url: url
            markup: '<p>decoded</p>'
            content_type: 'text/html; charset=utf-8'
        })
        assert markup == '<p>decoded</p>'
        assert charset or { panic('missing HTTP encoding') } == 'UTF-8'
    }
    markup, charset := loaded_browser_navigation_input(LoadedPage{
        url: 'file:///input.html'
        markup: '<p>local</p>'
    })
    assert markup == '<p>local</p>'
    assert charset == none
}

fn test_local_file_navigation_decodes_only_the_leading_byte_order_mark() {
	for sample in [
		['\ufeff<!doctype html><p>✓\ufeff</p>', '<!doctype html><p>✓\ufeff</p>', 'UTF-8'],
		['\ufeff\ufeff<p>日本語</p>', '\ufeff<p>日本語</p>', 'UTF-8'],
		['\xff\xfeA\x00\xff\xfe', 'A\ufeff', 'UTF-16LE'],
		['\xfe\xff\x00A\xfe\xff', 'A\ufeff', 'UTF-16BE'],
		['\xff\xfe', '', 'UTF-16LE'],
	] {
		loaded := LoadedPage{
			url: 'file:///input.html'
			markup: sample[0]
			content_type: 'text/html; charset=windows-1252'
		}
		// Preload discovery and navigation independently read the original bytes.
		for _ in 0 .. 2 {
			markup, charset := loaded_browser_navigation_input(loaded)
			assert markup == sample[1]
			assert (charset or { panic('missing BOM encoding') }) == sample[2]
		}
	}
}

fn test_navigation_keeps_unicode_literals_and_unmarked_files_intact() {
	for loaded in [
		LoadedPage{url: 'file:///plain.html', markup: '<p>\ufeff✓</p>'},
		LoadedPage{url: 'about:srcdoc', markup: '\ufeff<p>literal</p>'},
	] {
		markup, charset := loaded_browser_navigation_input(loaded)
		assert markup == loaded.markup
		assert charset == none
	}
	mut source := dom.Document.create(dom.url_about_blank())
	defer { source.finalize() }
	literal := '\ufeff<p>javascript result</p>'
	markup, charset := loaded_browser_navigation_input(LoadedPage{
		url: 'file:///source.html'
		markup: literal
		javascript_url_source: source
	})
	assert markup == literal
	assert (charset or { panic('missing string encoding') }) == 'UTF-8'
}

fn test_initial_command_line_html_loads_about_srcdoc_with_opaque_origin() {
	page_url, markup, source_label := initial_document('<!doctype html><title>CLI</title><p id="msg">hello</p>')
	assert page_url == 'about:srcdoc'
	assert source_label == 'command-line HTML'
	document_url := dom.dom_url_parse(page_url, dom.url_about_blank(), 'UTF-8') or {
		panic('failed to parse about:srcdoc')
	}
	prepared := prepare_loaded_browser_navigation_document(LoadedPage{
		url:          page_url
		markup:       markup
		status:       'Loaded locally'
		content_type: 'text/html'
	}, document_url, none, none, none, false)
	mut document := prepared.document
	defer { document.finalize() }
	parse_prepared_browser_navigation_document(prepared)
	assert document.url_string() == 'about:srcdoc'
	assert document.origin().is_opaque()
	msg := document.get_element_by_id('msg') or { panic('missing parsed CLI paragraph') }
	assert (msg.as_node().text_content() or { '' }) == 'hello'
	initiator := dom.URL{ value: 'https://example.test/' }.origin()
	assert browser_navigation_origin(document_url, initiator) == initiator
}
