module css

import dom
import os

fn test_local_link_media_mutations_keep_the_live_sheet_and_cssom_edits() {
	directory := os.join_path(os.temp_dir(), 'vox-link-media-${os.getpid()}')
	os.mkdir_all(directory)!
	defer { os.rmdir_all(directory) or {} }
	os.write_file(os.join_path(directory, 'sheet.css'), 'div { color: red }')!
	mut document := dom.Document.create(dom.URL{ value: 'file://${directory}/page.html' })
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

fn test_repeated_local_link_scans_retire_source_comparisons() {
	$if prealloc {
		directory := os.join_path(os.temp_dir(), 'vox-link-scan-${os.getpid()}')
		os.mkdir_all(directory)!
		defer { os.rmdir_all(directory) or {} }
		path := os.join_path(directory, 'sheet.css')
		padding := '/*' + 'padding'.repeat(16_384) + '*/'
		os.write_file(path, padding + 'div { color: red; background: url(image.png) }')!
		mut document := dom.Document.create(dom.URL{value: 'file://${directory}/page.html'})
		document.enable_native_storage()
		defer {
			document.finalize()
			document.release_native_storage()
		}
		mut root := document.create_element_ns(dom.namespace_html_uri, 'html')!
		mut link := document.create_element_ns(dom.namespace_html_uri, 'link')!
		link.set_attribute_value('rel', 'stylesheet')
		link.set_attribute_value('href', 'sheet.css')
		mut document_node := document.as_node()
		document_node.append_child(root.as_node())!
		mut root_node := root.as_node()
		root_node.append_child(link.as_node())!
		sync_document_style_elements(document)
		first := style_sheet_for_owner_node(document, link)?
		storage := document.native_storage().arena
		before := storage.usage().used
		for _ in 0 .. 8 {
			sync_document_style_elements(document)
			assert voidptr(style_sheet_for_owner_node(document, link)?) == voidptr(first)
		}
		assert storage.usage().used - before < 65_536
		os.write_file(path, padding + 'div { color: blue }')!
		sync_document_style_elements(document)
		second := style_sheet_for_owner_node(document, link)?
		assert voidptr(second) != voidptr(first)
		assert second.css_rules().rules[0].style()?.get_property_value('color') == 'blue'
		assert first.css_rules().rules[0].style()?.get_property_value('color') == 'red'
		assert first.css_rules().rules[0].style()?.get_property(.background_image)?.value.base_url? == 'file://${path}'
	}
}
