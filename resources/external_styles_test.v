module main

import css
import dom
import html
import platform

fn external_styles_test_document(markup string) &dom.Document {
	address := dom.URL{ value: 'https://styles.test/board/' }
	mut document := html.parse_navigation_document(markup, address, address.origin(), none) or {
		panic(err)
	}
	document.set_scripting_enabled_by_embedder(false)
	return document
}

fn external_styles_test_resources(names []string) map[string]PreloadedResource {
	mut resources := map[string]PreloadedResource{}
	for name in names {
		address := 'https://cdn.styles.test/${name}.css'
		resources[address] = PreloadedResource{
			url:          address
			body:         '.${name} { color: red }'
			source_url:   'https://styles.test/board/'
			final_url:    address
			request_type: 'stylesheet'
		}
	}
	return resources
}

// Resource sheets retain their real link owner and do not add author nodes.
fn external_styles_test_order(document &dom.Document) []string {
	mut order := []string{}
	for element in css.query_selector_all(unsafe { &dom.Node(document) }, 'link, style') {
		if element.local_name() == 'link' {
			order << 'link:' + element.get_attribute_value('title')
		} else {
			source := element.get_attribute_value('data-libweb-v-source-url')
			order << if source == '' { 'author' } else { source.all_after_last('/') }
		}
	}
	return order
}

fn test_alternate_link_stylesheets_apply_only_for_the_preferred_set() {
	mut document := external_styles_test_document('<!doctype html><head>' +
		'<link rel="stylesheet" title="switch" href="//cdn.styles.test/main.css">' +
		'<link rel="alternate stylesheet" href="//cdn.styles.test/main.css" title="Main">' +
		'<link rel="alternate stylesheet" href="//cdn.styles.test/dark.css" title="Dark">' +
		'<link rel="Alternate  StyleSheet" href="//cdn.styles.test/chosen.css" title="switch">' +
		'<link rel="alternate stylesheet" href="//cdn.styles.test/untitled.css">' +
		'<link rel="stylesheet" disabled href="//cdn.styles.test/disabled.css">' +
		'<link rel="stylesheet" href="//cdn.styles.test/plain.css">' +
		'</head><p>board</p>')
	defer { document.finalize() }
	root := unsafe { &dom.Node(document) }
	assert preferred_style_sheet_set_name(root) == 'switch'
	assert document_preload_resource_urls(document, document.base_url().serialize()) == [
		'https://cdn.styles.test/main.css',
		'https://cdn.styles.test/chosen.css',
		'https://cdn.styles.test/plain.css',
	]
	messages := install_external_styles(document, document.base_url().serialize(),
		external_styles_test_resources(['main', 'dark', 'chosen', 'untitled', 'disabled', 'plain']))
	assert messages == []
	assert external_styles_test_order(document) == ['link:switch', 'link:Main', 'link:Dark',
		'link:switch', 'link:', 'link:', 'link:']
}

fn test_link_stylesheets_keep_native_owners_and_tree_order_before_later_author_styles() {
	mut document := external_styles_test_document('<!doctype html><head>' +
		'<link rel="stylesheet" href="//cdn.styles.test/site.css">' +
		'<style>.site { color: green }</style></head><body>' +
		'<link rel="stylesheet" href="//cdn.styles.test/late.css"><p>board</p></body>')
	defer { document.finalize() }
	messages := install_external_styles(document, document.base_url().serialize(),
		external_styles_test_resources(['site', 'late']))
	assert messages == []
	assert external_styles_test_order(document) == ['link:', 'author', 'link:']
	links := css.query_selector_all(document.as_node(), 'link')
	for link in links {
		sheet := css.style_sheet_for_owner_node(document, link) or { panic('missing native link sheet') }
		assert voidptr(sheet.base.owner_node?) == voidptr(link)
		assert sheet.css_rules().length() == 1
		assert sheet.href()? == link.get_attribute_value('href').replace('//', 'https://')
		model := html.html_link_element_model_for_dom_element(unsafe { &dom.HTMLLinkElement(link) })
		assert model.event_count('load') == 1
		assert !sheet.base.origin_clean
	}
}

fn test_titled_author_style_names_the_preferred_set_before_later_links() {
	mut document := external_styles_test_document('<!doctype html><head>' +
		'<style title="Night">p { color: white }</style>' +
		'<link rel="stylesheet" title="Day" href="//cdn.styles.test/day.css">' +
		'<link rel="alternate stylesheet" title="Night" href="//cdn.styles.test/night.css">' +
		'</head><p>board</p>')
	defer { document.finalize() }
	root := unsafe { &dom.Node(document) }
	assert preferred_style_sheet_set_name(root) == 'Night'
	links := css.query_selector_all(root, 'link')
	assert !link_stylesheet_applies(links[0], 'Night')
	assert link_stylesheet_applies(links[1], 'Night')
	assert !link_stylesheet_applies(links[1], 'night')
}

fn test_preferred_stylesheet_set_discovery_observes_late_titles_and_reordering() {
	mut document := external_styles_test_document('<!doctype html><head><style id="first"></style><style id="second"></style></head><a title="other">link</a>')
	defer { document.finalize() }
	root := document.as_node()
	assert !document.may_have_tag_attribute('style', 'title')
	assert preferred_style_sheet_set_name(root) == ''
	mut first := document.get_element_by_id('first') or { panic('first') }
	mut second := document.get_element_by_id('second') or { panic('second') }
	second.set_attribute_value('title', 'Later')
	assert preferred_style_sheet_set_name(root) == 'Later'
	first.set_attribute_value('title', 'Earlier')
	assert preferred_style_sheet_set_name(root) == 'Earlier'
	first.set_attribute_value('title', '')
	assert preferred_style_sheet_set_name(root) == 'Later'
	second.remove_attribute('title')
	assert preferred_style_sheet_set_name(root) == ''
	second.set_attribute_value('title', 'Restored')
	assert preferred_style_sheet_set_name(root) == 'Restored'
}

fn test_parser_stylesheet_link_discovery_observes_attributes_and_tree_order() {
	mut document := external_styles_test_document('<!doctype html><head><link id="first"><link id="second"></head><body><span></span></body>')
	document.enable_native_storage()
	defer { document.release_native_storage() }
	defer { document.finalize() }
	mut discovery := ParserStylesheetLinkDiscovery{}
	mut first := document.get_element_by_id('first') or { panic('first') }
	second := document.get_element_by_id('second') or { panic('second') }
	temporary := platform.begin_thread_scratch('parser stylesheet link discovery test')
	links := discovery.links_in(document)
	temporary.finish()
	assert links.map(it.get_attribute_value('id')) == ['first', 'second']
	version := document.light_dom_link_version()
	body := document.body() or { panic('body') }
	unrelated := document.create_element('span')!
	mut body_node := body.as_node()
	body_node.append_child(unrelated.as_node())!
	if !dom.retain_unpruned_tag_queries && dom.tag_query_bit('link') != dom.tag_query_bit('span') {
		assert document.light_dom_link_version() == version
		assert voidptr(discovery.links_in(document).data) == voidptr(links.data)
	}

	first.set_attribute_value('href', '//cdn.styles.test/late.css')
	first.set_attribute_value('rel', 'stylesheet')
	assert discovery.install(document, document.base_url().serialize(),
		external_styles_test_resources(['late'])) == []
	assert css.style_sheet_for_owner_node(document, first) != none
	assert css.style_sheet_for_owner_node(document, second) == none

	mut head := first.as_node().parent() or { panic('head') }
	head.append_child(first.as_node())!
	assert discovery.links_in(document).map(it.get_attribute_value('id')) == ['second', 'first']
	head.remove_child(second.as_node())!
	assert discovery.links_in(document).map(it.get_attribute_value('id')) == ['first']

	fragment := document.create_document_fragment()
	mut fragment_node := fragment.as_node()
	mut nested := document.create_element('div')!
	mut nested_node := nested.as_node()
	mut inserted := document.create_element('link')!
	inserted.set_attribute_value('id', 'inserted')
	nested_node.append_child(inserted.as_node())!
	fragment_node.append_child(nested_node)!
	body_node.append_child(fragment_node)!
	assert discovery.links_in(document).map(it.get_attribute_value('id')) == ['first', 'inserted']
}

fn test_completion_resolves_the_live_preferred_set_only_for_titled_sheets() {
	mut document := external_styles_test_document('<!doctype html><head>' +
		'<style id="theme" title="Night"></style>' +
		'<link id="sheet" rel="alternate stylesheet" title="Night" href="dark.css"></head>')
	defer { document.finalize() }
	mut theme := document.get_element_by_id('theme') or { panic('theme') }
	mut sheet := document.get_element_by_id('sheet') or { panic('sheet') }
	assert link_stylesheet_applies(sheet, none)
	theme.set_attribute_value('title', 'Day')
	assert !link_stylesheet_applies(sheet, none)
	assert link_stylesheet_applies(sheet, 'Night')
	sheet.remove_attribute('title')
	assert !link_stylesheet_applies(sheet, none)
	sheet.set_attribute_value('rel', 'stylesheet')
	assert link_stylesheet_applies(sheet, none)
}
