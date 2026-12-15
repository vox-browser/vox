module css

import dom
import os
import platform

fn test_batch_local_links_preserve_order_missing_files_and_live_policy() {
	dir := os.join_path(os.temp_dir(), 'vox-sheet-reads-${os.getpid()}')
	os.mkdir_all(dir)!
	defer { os.rmdir_all(dir) or {} }
	os.write_file(os.join_path(dir, 'a.css'), 'a{color:red}')!
	os.write_file(os.join_path(dir, 'b.css'), 'b{color:blue}')!
	os.write_file(os.join_path(dir, 'empty.css'), '')!
	os.write_file(os.join_path(dir, 'large.css'), ' '.repeat(65537))!
	mut document := dom.Document.create(dom.URL{ value: 'file://${dir}/page.html' })
	defer { document.finalize() }
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	mut node := unsafe { &dom.Node(document) }
	node.append_child(root.as_node())!
	mut parent := root.as_node()
	// Leave a short final lane with either three or six readers.
	for i in 0 .. 338 {
		mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
		link.set_attribute_value('rel', 'stylesheet')
		name := match i {
			1 { 'missing.css' }
			35 { 'empty.css' }
			70 { 'large.css' }
			else {
				if i % 2 == 0 { 'a.css' } else { 'b.css' }
			}
		}
		link.set_attribute_value('href', name)
		if i == 4 { link.set_attribute_value('type', 'text/plain') }
		parent.append_child(link.as_node())!
	}
	sync_document_style_elements(document)
	holder := css_author_style_sheets_for(document)
	assert holder.link_sources.len == 336
	assert holder.link_sources[1].css_text == 'a{color:red}'
	assert holder.link_sources[2].css_text == 'b{color:blue}'
	assert holder.link_sources[33].css_text == ''
	assert holder.link_sources[68].css_text.len == 65537
	assert holder.link_sources[335].css_text == 'b{color:blue}'
	os.write_file(os.join_path(dir, 'a.css'), 'a{color:tan}')!
	os.write_file(os.join_path(dir, 'missing.css'), 'p{}')!
	sync_document_style_elements(document)
	assert holder.link_sources.len == 337
	assert holder.link_sources[0].css_text == 'a{color:tan}'
	assert holder.link_sources[1].css_text == 'p{}'
	assert holder.link_sources[335].css_text == 'a{color:tan}'
	assert holder.link_sources[336].css_text == 'b{color:blue}'
}

fn test_initial_sheet_reads_end_with_outer_layout_and_check_live_links() {
	dir := os.join_path(os.temp_dir(), 'vox-sheet-snapshot-${os.getpid()}')
	os.mkdir_all(dir)!
	defer { os.rmdir_all(dir) or {} }
	path := os.join_path(dir, 'a.css')
	os.write_file(path, 'a{}')!
	os.write_file(os.join_path(dir, 'b.css'), 'b{}')!
	mut document := dom.Document.create(dom.URL{ value: 'file://${dir}/page.html' })
	defer { document.finalize() }
	assert begin_initial_sheet_reads(document).holder == unsafe { nil }
	document.set_scripting_enabled_by_embedder(false)
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	mut node := unsafe { &dom.Node(document) }
	node.append_child(root.as_node())!
	mut parent := root.as_node()
	mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
	link.set_attribute_value('rel', 'stylesheet')
	link.set_attribute_value('href', 'a.css')
	parent.append_child(link.as_node())!
	sync_document_style_elements(document)
	holder := css_author_style_sheets_for(document)
	os.write_file(path, 'p{}')!
	scope := begin_initial_sheet_reads(document)
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'p{}'
	os.write_file(path, 'q{}')!
	nested := begin_initial_sheet_reads(document)
	nested.finish()
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'p{}'
	scope.finish()
	next := begin_initial_sheet_reads(document)
	defer { next.finish() }
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'q{}'
	link.set_attribute_value('href', 'b.css')
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'b{}'
	link.set_attribute_value('type', 'text/plain')
	sync_document_style_elements(document)
	assert holder.link_sources.len == 0
}

fn test_sized_local_sheet_reads_check_length_and_preserve_binary_input() {
	dir := os.join_path(os.temp_dir(), 'vox-sized-sheet-${os.getpid()}')
	os.mkdir_all(dir)!
	defer { os.rmdir_all(dir) or {} }
	path := os.join_path(dir, 'input.css')
	assert read_sized_local_sheet(path, 0) == none
	for text in ['', 'a{}', '\xff\xfea\x00{\x00}\x00', 'x'.repeat(local_sheet_worker_max_bytes)] {
		os.write_file(path, text)!
		assert read_sized_local_sheet(path, text.len)? == text
		assert read_sized_local_sheet(path, text.len + 1) == none
		assert read_sized_local_sheet(path, text.len - 1) == none
	}
	os.write_file(path, 'y'.repeat(local_sheet_worker_max_bytes + 1))!
	assert read_sized_local_sheet(path, local_sheet_worker_max_bytes) == none
	assert read_sized_local_sheet(path, local_sheet_worker_max_bytes + 1) == none
}

fn test_link_source_keys_compare_all_fields_and_distinguish_removal_from_a_hit() {
	key := LinkStyleSourceKey{
		owner_id: dom.UniqueNodeID(1)
		location: 'https://example.test/a.css'
		response_url: 'https://example.test/b.css'
		css_text: 'a{}'
	}
	other := LinkStyleSourceKey{...key, owner_id: dom.UniqueNodeID(2)}
	previous := [key, other]
	first := DocumentStyleSource{cache_key: key, media: 'print'}
	second := DocumentStyleSource{cache_key: other}
	assert changed_link_source_keys(previous, [first, second]) == none
	assert changed_link_source_keys(previous, [second, first])? == [other, key]
	assert changed_link_source_keys(previous, [first])? == [key]
	removed := changed_link_source_keys(previous, []) or { panic('lost removal') }
	assert removed.len == 0
	assert changed_link_source_keys(removed, []) == none
	for replacement in [key, LinkStyleSourceKey{...other, location: key.response_url},
		LinkStyleSourceKey{...other, response_url: key.location},
		LinkStyleSourceKey{...other, css_text: 'b{}'}] {
		current := [first, DocumentStyleSource{cache_key: replacement}]
		assert changed_link_source_keys(previous, current)? == [key, replacement]
	}
}

fn test_unchanged_link_source_keys_need_no_temporary_array() {
	sources := []DocumentStyleSource{len: 722, init: DocumentStyleSource{
		cache_key: LinkStyleSourceKey{owner_id: dom.UniqueNodeID(index + 1), css_text: 'a{}'}
	}}
	previous := sources.map(it.cache_key)
	mut arena := platform.new_arena('link source keys')
	defer { arena.release() }
	entry := arena.enter()
	defer { arena.leave(entry) }
	before := arena.usage().used
	if _ := changed_link_source_keys(previous, sources) {
		panic('unchanged sources replaced')
	}
	used := arena.usage().used - before
	eprintln('Link source key bytes: ${used}')
	if !eager_link_source_keys && !trace_local_sheet_reads {
		assert used == 0
	}
}
