module html

import dom

fn test_empty_and_removed_body_background_clear_the_url() {
	mut document := dom.Document.create(dom.URL{value: 'https://example.test/page'})
	mut element := document.create_element_ns(ns_html, 'body') or { panic(err) }
	body := unsafe { &dom.HTMLBodyElement(element) }
	html_body_element_attribute_changed(body, 'background', none, 'tile.png', none)
	assert body.background_url_ != none
	html_body_element_attribute_changed(body, 'background', 'tile.png', '', none)
	assert body.background_url_ == none
	html_body_element_attribute_changed(body, 'background', '', none, none)
	assert body.background_url_ == none
	assert html_body_presentational_hints({'background': ''}, map[string]string{}, document.url).background_image == none
}
