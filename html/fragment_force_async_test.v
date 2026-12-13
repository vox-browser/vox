module html

import dom

fn test_fragment_scripts_retain_force_async_without_async_attribute() {
	mut document := dom.Document.create(dom.url_about_blank())
	document.set_document_type(.html)
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	context := document.create_element_ns(ns_html, 'div') or { panic(err) }
	for mode in [dom.ParserScriptingMode.fragment, .inert] {
		nodes := parse_html_fragment_with_options(context, '<script src="/test.js"></script>', .no, mode)
		element := nodes[0].as_element() or { panic('missing script') }
		model := html_script_element_model_for_dom_element(unsafe { &dom.HTMLScriptElement(element) })
		assert model.async_() == (mode == .fragment)
		assert model.is_force_async() == (mode == .fragment)
		assert model.is_parser_inserted() == (mode == .inert)
	}
}
