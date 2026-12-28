module css

import dom
import platform

fn test_html_hint_dispatch_tracks_alignment_and_filters() ! {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	for tag in ['DIV', 'p', 'H3', 'h6'] {
		mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', tag)!
		mut hints := []StyleProperty{}
		collect_html_presentational_hints(mut hints, element, [])
		assert hints.len == 0
		element.set_attribute_value('align', 'CeNtEr')
		collect_html_presentational_hints(mut hints, element, [.width])
		assert hints.len == 0
		collect_html_presentational_hints(mut hints, element, [.text_align])
		assert hints.len == 1
		assert hints[0].property_id == .text_align
		expected := if tag == 'DIV' { Keyword.libweb_center } else { Keyword.center }
		assert computed_interpolation_style_value_keyword(hints[0].value)? == expected
		element.set_attribute_value('align', 'justify')
		collect_html_presentational_hints(mut hints, element, [])
		assert hints.len == 2
		assert computed_interpolation_style_value_keyword(hints[1].value)? == .justify
		element.set_attribute_value('align', 'invalid')
		collect_html_presentational_hints(mut hints, element, [])
		assert hints.len == 2
	}
}

fn test_html_hint_dispatch_preserves_link_color_and_dimensions() ! {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_normal_link_color(dom.Color{ r: 0x12, g: 0x34, b: 0x56, a: 0xff })
	mut anchor := document.create_element_ns('http://www.w3.org/1999/xhtml', 'a')!
	anchor.set_attribute_value('href', 'https://example.com/')
	mut hints := []StyleProperty{}
	collect_element_presentational_hints(mut hints, anchor, [])
	collect_html_presentational_hints(mut hints, anchor, [])
	assert hints.len == 1
	assert hints[0].property_id == .color
	for tag in ['IMG', 'table'] {
		mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', tag)!
		element.set_attribute_value('width', '123')
		hints.clear()
		collect_html_presentational_hints(mut hints, element, [.width])
		assert hints.len == 1
		assert hints[0].property_id == .width
		assert hints[0].value.css_text == '123px'
	}
}

fn test_html_hint_dispatch_avoids_temporary_tag_strings() ! {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	for tag in ['div', 'span'] {
		mut element := document.create_element_ns('http://www.w3.org/1999/xhtml', tag)!
		element.set_attribute_value('class', 'message')
		mut arena := platform.new_arena('HTML hint dispatch')
		defer { arena.release() }
		entry := arena.enter()
		defer { arena.leave(entry) }
		mut hints := []StyleProperty{}
		requested := ComputedInterpolationPropertyIDs{}
		before := arena.usage().used
		for _ in 0 .. 256 {
			collect_html_presentational_hints(mut hints, element, requested)
		}
		used := arena.usage().used - before
		eprintln('HTML hint bytes for ${tag}: ${used}')
		assert hints.len == 0
		if !retain_general_html_hints && !trace_html_hints {
			assert used == 0
		}
	}
}

fn test_empty_hint_dispatch_tracks_alignment_mutations_and_link_state() ! {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_document_type(.html)
	computer := StyleComputer.new(document)
	for tag in ['div', 'p', 'h1', 'h6', 'span', 'strong', 'time'] {
		mut element := document.create_element(tag)!
		subject := dom.AbstractElement.new(element, none)
		element.set_attribute_value('class', 'align')
		assert html_hints_definitely_empty(element)
		assert computer.cascade_presentational_hints(subject, []).len == 0
		element.set_attribute_value('align', 'right')
		hints := computer.cascade_presentational_hints(subject, [])
		if tag in ['span', 'strong', 'time'] {
			assert hints.len == 0
		} else {
			assert !html_hints_definitely_empty(element)
			assert hints.len == 1
			assert hints[0].property_id == .text_align
			assert computer.cascade_presentational_hints(subject, [.width]).len == 0
		}
		element.remove_attribute('align')
		assert html_hints_definitely_empty(element)
	}
	document.set_active_link_color(dom.Color{ r: 1, g: 2, b: 3, a: 255 })
	mut anchor := document.create_element('a')!
	anchor.set_attribute_value('href', '/')
	anchor.set_being_activated(true)
	assert !html_hints_definitely_empty(anchor)
	assert computer.cascade_presentational_hints(dom.AbstractElement.new(anchor, none), []).len == 1
	mut image := document.create_element('img')!
	image.set_attribute_value('width', '123')
	assert !html_hints_definitely_empty(image)
	assert computer.cascade_presentational_hints(dom.AbstractElement.new(image, none), [.width]).len == 1
}
