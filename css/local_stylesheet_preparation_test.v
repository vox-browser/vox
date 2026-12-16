module css

import dom
import os

fn local_preparation_source(location string, text string) DocumentStyleSource {
	return DocumentStyleSource{cache_key: LinkStyleSourceKey{location: location, css_text: text}}
}

fn test_largest_later_local_sheet_gets_a_dedicated_worker() {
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
	// Exercise repeated job windows and a replacement in the partial final window.
	count := local_sheet_read_threshold * 2 + 2
	for i in 0 .. count {
		mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
		link.set_attribute_value('rel', 'stylesheet')
		link.set_attribute_value('href', '${i}.css')
		root.append_child(link)
		padding := if i == 1 { 50000 } else if i == 5 || i == 7 { 40000 } else if i % 3 == 0 { 5000 } else if i % 3 == 1 { 2200 } else { 0 }
		os.write_file(os.join_path(directory, '${i}.css'), '/*' + 'a'.repeat(padding) +
			'*/.sheet${i}{color:red}')!
	}
	for color in ['blue', 'green'] {
		os.write_file(os.join_path(directory, '42.css'), '/*' + 'b'.repeat(6000) +
			'*/.sheet42{color:${color}}')!
		os.write_file(os.join_path(directory, '${count - 1}.css'), '/*' + 'c'.repeat(4500) +
			'*/.sheet${count - 1}{color:${color}}')!
		sync_document_style_elements(document)
		holder := css_author_style_sheets_for(document)
		assert holder.link_sheets.len == count
		for i, sheet in holder.link_sheets {
			assert sheet.rules.length() == 1
			text := sheet.rules.rules[0].css_text()
			assert text.starts_with('.sheet${i} ')
			if i == 42 || i == count - 1 { assert text.contains(color) }
		}
	}
}

fn test_installer_can_claim_queued_sheets_without_shifting_worker_completions() {
	if wait_for_queued_sheets { return }
	window := local_sheet_job_window()
	assert window <= preloaded_stylesheet_small_slots()
	queue := &SmallSheetQueue{}
	jobs := chan SmallSheetJob{cap: window}
	ready := chan bool{cap: window}
	for index in 0 .. window {
		jobs <- SmallSheetJob{index, 'p{}'}
	}
	// Force the worker to see two stale jobs before the next live one.
	assert queue.claim(0)
	assert queue.claim(1)
	jobs.close()
	worker := spawn prepare_small_local_sheets(queue, jobs, ready)
	worker.wait()
	assert ready.len == window - 2
	for index in 2 .. window {
		assert !queue.claim(index)
	}
	assert queue.claim(window)
	ready.close()
}

fn test_small_local_sheet_queue_respects_source_boundaries() {
	mut document := dom.Document.create(dom.URL{value: 'file:///page.html'})
	defer { document.finalize() }
	text := 'x'.repeat(local_sheet_worker_minimum_bytes)
	local := local_preparation_source('file:///small.css', text)
	sources := [
		local,
		local_preparation_source('https://example.org/a.css', text),
		local_preparation_source('file:///short.css', text[1..]),
		local,
		local_preparation_source('file:///utf16.css', '\xff\xfe' + text),
		local_preparation_source('file:///upper.css', 'y'.repeat(small_preloaded_stylesheet_source_bytes)),
		local_preparation_source('file:///large.css', 'z'.repeat(small_preloaded_stylesheet_source_bytes + 1)),
	]
	indices := queued_local_sheet_indices(document, sources, '')
	if preloaded_stylesheet_syntax_eligible(text) {
		assert indices == [3, 5]
	} else {
		assert indices.len == 0
	}
}

fn test_local_sheet_batch_skips_duplicates_and_respects_worker_limits() {
	$if macos && prealloc {
		if single_staged_sheet || single_large_local_sheet { return }
		mut document := dom.Document.create(dom.URL{value: 'file:///page.html'})
		defer { document.finalize() }
		largest := 'x'.repeat(stylesheet_worker_share)
		if !preloaded_stylesheet_syntax_eligible(largest) { return }
		link := local_preparation_source('file:///large.css', largest)
		other := local_preparation_source('file:///other.css', 'a'.repeat(40000))
		mut sources := [local_preparation_source('file:///first.css', 'b'.repeat(40000)),
			link, other, other, local_preparation_source('https://example.org/a', 'c'.repeat(40000)),
			local_preparation_source('file:///wide.css', '\xfe\xff' + 'd'.repeat(40000))]
		assert queued_local_sheet_indices(document, sources, largest) == [2]
		for i in 0 .. 10 {
			sources << local_preparation_source('file:///sheet.css', 's'.repeat(40000) + i.str())
		}
		batch := queued_local_sheet_indices(document, sources, largest)
		assert batch.len == preloaded_stylesheet_syntax_slots - 1
		assert batch[1] == 6
		assert queued_local_sheet_indices(document, sources, 'z'.repeat(concurrent_stylesheet_max_bytes - 39999)).len == 0
	}
}

fn test_short_local_sheet_is_staged_once_without_changing_fetch_threshold() {
	$if macos && prealloc {
		source := '.short{color:red}' + ' '.repeat(2300)
		if !preloaded_stylesheet_syntax_eligible(' '.repeat(stylesheet_syntax_minimum_bytes)) { return }
		assert preloaded_stylesheet_syntax_eligible(source) == (source.len >= local_sheet_worker_minimum_bytes)
		defer { release_unused_stylesheet_syntax() }
		fetch_worker := spawn prepare_preloaded_stylesheet_syntax(source, PreloadedStylesheetSyntaxOptions{})
		fetch_worker.wait()
		assert preloaded_stylesheet_syntax_.take(source) == none
		if source.len < local_sheet_worker_minimum_bytes { return }
		jobs := chan SmallSheetJob{cap: 1}
		ready := chan bool{cap: 1}
		jobs <- SmallSheetJob{0, source}
		jobs.close()
		worker := spawn prepare_small_local_sheets(&SmallSheetQueue{}, jobs, ready)
		worker.wait()
		assert ready.len == 1
		ready.close()
		mut staged := preloaded_stylesheet_syntax_.take(source) or { panic('missing short local sheet') }
		defer { staged.discard() }
		assert staged.rules.len == 1
		assert preloaded_stylesheet_syntax_.take(source) == none
	}
}
