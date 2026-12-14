module css

import dom
import os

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
	for i in 0 .. 106 {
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
	assert holder.link_sources.len == 104
	assert holder.link_sources[1].css_text == 'a{color:red}'
	assert holder.link_sources[2].css_text == 'b{color:blue}'
	assert holder.link_sources[33].css_text == ''
	assert holder.link_sources[68].css_text.len == 65537
	assert holder.link_sources[103].css_text == 'b{color:blue}'
	os.write_file(os.join_path(dir, 'a.css'), 'a{color:tan}')!
	os.write_file(os.join_path(dir, 'missing.css'), 'p{}')!
	sync_document_style_elements(document)
	assert holder.link_sources.len == 105
	assert holder.link_sources[0].css_text == 'a{color:tan}'
	assert holder.link_sources[1].css_text == 'p{}'
	assert holder.link_sources[103].css_text == 'a{color:tan}'
}
