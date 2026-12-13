module dom

@[heap]
struct ChildTextStyleSheet {
	text string
}

fn capture_child_text_style_sheet(_ &Node, text string, _ &Element, _ string, _ string, _ ?string) voidptr {
	return &ChildTextStyleSheet{text: text}
}

fn test_style_sheet_uses_direct_child_text_for_html_and_svg() {
	previous_hooks := dom_style_sheet_scope_hooks
	defer { install_style_sheet_scope_hooks(previous_hooks) }
	install_style_sheet_scope_hooks(StyleSheetScopeHooks{create_a_css_style_sheet: capture_child_text_style_sheet})
	for namespace_uri in ['http://www.w3.org/1999/xhtml', 'http://www.w3.org/2000/svg'] {
		mut document := Document.create(url_about_blank())
		mut style := document.create_element_ns(namespace_uri, 'style') or { panic(err) }
		mut style_node := style.as_node()
		style_node.append_child(Text.new(document, 'a { color: red }').as_node()) or { panic(err) }
		nested := document.create_element_ns(namespace_uri, 'script') or { panic(err) }
		mut nested_node := nested.as_node()
		nested_node.append_child(Text.new(document, 'this is not css').as_node()) or { panic(err) }
		style_node.append_child(nested_node) or { panic(err) }
		style_node.append_child(Text.new(document, 'b { color: blue }').as_node()) or { panic(err) }
		mut document_node := document.as_node()
		document_node.append_child(style_node) or { panic(err) }
		mut base := style.style_element_base() or { panic('style owner') }
		base.update_a_style_block(.dynamic)
		sheet := unsafe { &ChildTextStyleSheet(base.sheet()) }
		assert sheet.text == 'a { color: red }b { color: blue }'
	}
}
