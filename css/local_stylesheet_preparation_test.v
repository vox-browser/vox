module css

import dom
import os

fn local_preparation_source(location string, text string) DocumentStyleSource {
	return DocumentStyleSource{cache_key: LinkStyleSourceKey{location: location, css_text: text}}
}

fn test_largest_later_local_sheet_is_the_only_preparation_candidate() {
	first := local_preparation_source('file:///first.css', 'a'.repeat(80000))
	small := local_preparation_source('file:///small.css', 'p{}')
	remote := local_preparation_source('https://example.org/test.css', 'b'.repeat(90000))
	wide := local_preparation_source('file:///utf16.css', '\xff\xfe' + 'c'.repeat(90000))
	assert local_stylesheet_candidate([first, small, remote, wide]) == none
	middle := local_preparation_source('file:///middle.css', 'd'.repeat(49000))
	last := local_preparation_source('file:///last.css', 'e'.repeat(36000))
	chosen := local_stylesheet_candidate([first, middle, remote, last]) or { panic('missing sheet') }
	assert chosen.str == middle.cache_key.css_text.str
}

fn test_local_sheet_worker_preserves_order_and_live_file_replacement() {
	directory := os.join_path(os.temp_dir(), 'vox-sheet-order-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	defer { release_unused_stylesheet_syntax() }
	mut document := dom.Document.create(dom.URL{value: 'file://${directory}/page.html'})
	defer { document.finalize() }
	mut node := document.as_node()
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	node.append_child(root.as_node())!
	for name in ['first', 'large', 'last'] {
		mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
		link.set_attribute_value('rel', 'stylesheet')
		link.set_attribute_value('href', name + '.css')
		root.append_child(link)
		os.write_file(os.join_path(directory, name + '.css'), '.${name}{color:red}')!
	}
	for color in ['blue', 'green'] {
		text := '.large {color:${color}}' + '.padding {color:red}'.repeat(1900)
		os.write_file(os.join_path(directory, 'large.css'), text)!
		sync_document_style_elements(document)
		holder := css_author_style_sheets_for(document)
		assert holder.link_sheets.len == 3
		for i, name in ['first', 'large', 'last'] {
			sheet := holder.link_sheets[i]
			assert sheet.rules.rules[0].css_text().starts_with('.' + name)
			if i == 1 {
				assert sheet.rules.length() == 1901
				assert sheet.rules.rules[0].css_text().contains(color)
			}
		}
	}
}

fn test_small_local_sheet_window_preserves_interleaved_order_and_replacements() {
	directory := os.join_path(os.temp_dir(), 'vox-small-sheets-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	defer { release_unused_stylesheet_syntax() }
	mut document := dom.Document.create(dom.URL{value: 'file://${directory}/page.html'})
	defer { document.finalize() }
	mut node := document.as_node()
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	node.append_child(root.as_node())!
	for i in 0 .. local_sheet_read_threshold {
		mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
		link.set_attribute_value('rel', 'stylesheet')
		link.set_attribute_value('href', '${i}.css')
		root.append_child(link)
		padding := if i == 1 { 40000 } else if i % 3 == 0 { 5000 } else { 0 }
		os.write_file(os.join_path(directory, '${i}.css'), '/*' + 'a'.repeat(padding) +
			'*/.sheet${i}{color:red}')!
	}
	for color in ['blue', 'green'] {
		os.write_file(os.join_path(directory, '42.css'), '/*' + 'b'.repeat(6000) +
			'*/.sheet42{color:${color}}')!
		sync_document_style_elements(document)
		holder := css_author_style_sheets_for(document)
		assert holder.link_sheets.len == local_sheet_read_threshold
		for i, sheet in holder.link_sheets {
			assert sheet.rules.length() == 1
			text := sheet.rules.rules[0].css_text()
			assert text.starts_with('.sheet${i} ')
			if i == 42 { assert text.contains(color) }
		}
	}
}

fn test_installer_can_claim_queued_sheets_without_shifting_worker_completions() {
	if wait_for_queued_sheets { return }
	queue := &SmallSheetQueue{}
	jobs := chan SmallSheetJob{cap: 4}
	ready := chan bool{cap: 4}
	for index in 0 .. 4 {
		jobs <- SmallSheetJob{index, 'p{}'}
	}
	// Force the worker to see two stale jobs before the next live one.
	assert queue.claim(0)
	assert queue.claim(1)
	jobs.close()
	worker := spawn prepare_small_local_sheets(queue, jobs, ready)
	worker.wait()
	assert ready.len == 2
	assert !queue.claim(2)
	assert !queue.claim(3)
	assert queue.claim(4)
	ready.close()
}

fn test_local_sheet_queue_accepts_small_files_without_changing_fetch_admission() {
	release_unused_stylesheet_syntax()
	defer { release_unused_stylesheet_syntax() }
	mut document := dom.Document.create(dom.URL{value: 'file:///page.html'})
	defer { document.finalize() }
	text := '/*' + 'x'.repeat(1008) + '*/a{color:red}'
	assert text.len == 1024
	location := 'file:///small.css'
	local := local_preparation_source(location, text)
	sources := [local, local_preparation_source('https://example.org/a.css', text),
		local_preparation_source('file:///short.css', text[1..]), local]
	indices := small_local_sheet_indices(document, sources)
	if !preloaded_stylesheet_syntax_eligible(text) {
		assert indices.len == 0
		return
	}
	assert indices == [3]
	fetch := spawn prepare_preloaded_stylesheet_syntax(text, PreloadedStylesheetSyntaxOptions{})
	fetch.wait()
	assert preloaded_stylesheet_syntax_.take(text) == none
	worker := spawn stage_stylesheet_syntax(text, PreloadedStylesheetSyntaxOptions{prefer_worker_selectors: true})
	worker.wait()
	remote := parse_css_stylesheet_in_workspace(ParsingParams{document: document}, text,
		'https://example.org/a.css', none, true)
	assert preloaded_stylesheet_syntax_.small.count == 1
	sheet := parse_css_stylesheet_in_workspace(ParsingParams{document: document}, text,
		location, none, true)
	assert preloaded_stylesheet_syntax_.small.count == 0
	assert sheet.rules.length() == 1
	assert sheet.rules.rules[0].css_text() == remote.rules.rules[0].css_text()
}
