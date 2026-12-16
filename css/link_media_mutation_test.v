module css

import dom
import os
import url as liburl

fn test_local_link_media_mutations_keep_the_live_sheet_and_cssom_edits() {
	// This fixture edits CSSOM, which requires a same-origin sheet.
	if !liburl.file_scheme_urls_have_tuple_origins() {
		liburl.set_file_scheme_urls_have_tuple_origins()
	}
	directory := os.join_path(os.temp_dir(), 'vox-link-media-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	os.write_file(os.join_path(directory, 'sheet.css'), 'div { color: red }')!
	mut document := dom.Document.create(dom.URL{ value: 'file://${directory}/page.html' })
	defer { document.finalize() }
	document.set_origin(document.url.origin())
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
	link.set_attribute_value('rel', 'stylesheet')
	link.set_attribute_value('href', 'sheet.css')
	link.set_attribute_value('media', 'screen')
	mut document_node := unsafe { &dom.Node(document) }
	document_node.append_child(root.as_node())!
	mut root_node := root.as_node()
	root_node.append_child(link.as_node())!
	sync_document_style_elements(document)
	mut sheet := style_sheet_for_owner_node(document, link) or { panic('missing link sheet') }
	assert sheet.base.media.matches()
	assert sheet.insert_rule('span { color: blue }', 1)! == 1
	assert sheet.css_rules().length() == 2

	link.set_attribute_value('media', 'print')
	assert sheet.base.media.media_text() == 'print'
	sync_document_style_elements(document)
	assert !sheet.base.media.matches()
	assert voidptr(style_sheet_for_owner_node(document, link)?) == voidptr(sheet)
	assert sheet.css_rules().length() == 2

	link.remove_attribute('media')
	assert sheet.base.media.media_text() == ''
	sync_document_style_elements(document)
	assert sheet.base.media.matches()
	assert voidptr(style_sheet_for_owner_node(document, link)?) == voidptr(sheet)
	assert sheet.css_rules().length() == 2
}

fn test_local_link_location_reuse_observes_file_policy_and_href_changes() {
	directory := os.join_path(os.temp_dir(), 'vox-link-reuse-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	path := os.join_path(directory, 'sheet.css')
	os.write_file(path, 'a {color:red}')!
	mut document := dom.Document.create(dom.URL{value: 'file://${directory}/page.html'})
	defer { document.finalize() }
	mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
	mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
	link.set_attribute_value('rel', 'stylesheet')
	link.set_attribute_value('href', 'sheet.css')
	mut node := document.as_node()
	node.append_child(root.as_node())!
	root.append_child(link)
	sync_document_style_elements(document)
	holder := css_author_style_sheets_for(document)
	first := holder.link_locations[0].url
	sync_document_style_elements(document)
	assert holder.link_locations[0].url.str == first.str
	os.write_file(path, 'a {color:green}')!
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'a {color:green}'
	os.write_file(path + '.new', 'b {color:green}')!
	os.rename(path + '.new', path)!
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'b {color:green}'
	link.set_attribute_value('type', 'text/plain')
	sync_document_style_elements(document)
	assert holder.link_sheets.len == 0
	link.remove_attribute('type')
	sync_document_style_elements(document)
	assert holder.link_sheets.len == 1
	os.rm(path)!
	sync_document_style_elements(document)
	assert holder.link_sheets.len == 0
	os.write_file(os.join_path(directory, 'other.css'), 'p {color:red}')!
	link.set_attribute_value('href', 'other.css')
	sync_document_style_elements(document)
	assert holder.link_sources[0].css_text == 'p {color:red}'
	assert holder.link_locations[0].url != first
	link.set_attribute_value('rel', 'icon')
	sync_document_style_elements(document)
	assert holder.link_locations.len == 0
}
