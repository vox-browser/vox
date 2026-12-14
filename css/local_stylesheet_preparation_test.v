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
