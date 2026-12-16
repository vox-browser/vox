module css

import dom

fn test_simple_declaration_reuse_preserves_grammar_importance_and_mutation() {
	mut document := dom.Document.create(dom.URL{value: 'https://declarations.example/base/'})
	defer { document.finalize() }
	source := '.card{width:10px;width:25%;color:#123abc!important;color:red;display:invalid;--size:7px;height:var(--size);margin:1px 2px;background-image:url(../image.png)}'
	params := ParsingParams{document: document}
	mut expected_parser := RuleSelectorParser.create_for_stylesheet(params, source)
	expected := expected_parser.parse_as_css_stylesheet(none, none)
	for _ in 0 .. 3 {
		mut sheet := parse_css_stylesheet_in_workspace(params, source, none, none, true)
		begin_parsed_value_cache()
		mut actual := sheet.rules.rules[0].style() or {
			end_parsed_value_cache()
			panic('missing materialized declarations')
		}
		assert '10px' in css_parsed_value_cache[int(PropertyID.width)]
		end_parsed_value_cache()
		control := expected.rules.rules[0].style()?
		for property in ['width', 'color', 'display', '--size', 'height', 'margin', 'background-image'] {
			assert actual.get_property_value(property) == control.get_property_value(property)
			assert actual.get_property_priority(property) == control.get_property_priority(property)
		}
		assert actual.get_property_value('display') == ''
		actual.set_property('width', '999px', '')!
		assert control.get_property_value('width') == '25%'
	}
}

fn test_context_sensitive_declaration_spellings_keep_the_ordinary_parser() {
	for text in [r'url(../image.png)', r'"family"', r'var(--x, 1px)',
		r'calc(1px + 2%)', r'attr(data-size px)', r'v\61 r(--x)', 'env(safe-area-inset-top)',
		'light-dark(red, blue)', 'var(--x) trailing'] {
		assert !simple_declaration_spelling(text)
	}
}

fn test_large_deferred_block_preserves_late_cached_values_and_custom_priority() {
	mut document := dom.Document.create(dom.URL{value: 'https://declarations.example/'})
	defer { document.finalize() }
	begin_parsed_value_cache()
	defer { end_parsed_value_cache() }
	mut parser := RuleSelectorParser{document: document}
	mut sources := []DeferredPropertySource{}
	for i in 0 .. 40 {
		sources << pack_deferred_property_source('--gap-${i}', '${i}px', .no)
	}
	mut custom := CSSStyleProperties{}
	parser.write_source_declarations(sources, mut custom)
	assert custom.get_property_value('--gap-39') == '39px'
	sources << pack_deferred_property_source('width', 'var(--gap-1, 4px)', .no)
	sources << pack_deferred_property_source('height', '18px', .yes)
	sources << pack_deferred_property_source('--gap-1', '7px', .yes)
	sources << pack_deferred_property_source('--gap-1', '9px', .no)
	sources << pack_deferred_property_source('display', 'invalid', .no)
	mut mixed := CSSStyleProperties{}
	parser.write_source_declarations(sources, mut mixed)
	assert '18px' in css_parsed_value_cache[int(PropertyID.height)]
	assert mixed.get_property_value('width') == 'var(--gap-1, 4px)'
	assert mixed.get_property_value('height') == '18px'
	assert mixed.get_property_priority('height') == 'important'
	assert mixed.get_property_value('display') == ''
	assert mixed.get_property_value('--gap-1') == '7px'
	assert custom.get_property_value('--gap-1') == '1px'
}

fn test_simple_inline_blocks_keep_cssom_order_and_independent_mutation() {
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	params := ParsingParams{document: document}
	assert simple_inline_block(params, 'width:1px') == none
	begin_parsed_value_cache()
	defer { end_parsed_value_cache() }
	for text in [' display: none; ', 'width : 40px; height:40px; width:20%',
		'color: var(--foreground);', 'margin:1px 2px; margin-top: 3px', 'opacity:0.08'] {
		expected := parse_css_property_declaration_block_for_style_properties(params, text)
		if !tokenize_inline_blocks {
			actual := simple_inline_block(params, text)?
			assert actual.serialized() == expected.serialized()
		}
		mut first := document.create_element_ns(dom.namespace_html_uri, 'div')!
		mut second := document.create_element_ns(dom.namespace_html_uri, 'div')!
		first.set_attribute_value('style', text)
		second.set_attribute_value('style', text)
		mut a := inline_style_for_element(first)?
		b := inline_style_for_element(second)?
		assert a.serialized() == expected.serialized()
		a.set_property('width', '999px', '')!
		assert b.serialized() == expected.serialized()
	}
	for text in ['color:red!important', 'width:1px;--x:red', 'background:url(a;b)',
		'width:1px;bad', 'display:invalid', r'c\6flor:red', 'color:var(--x, blue)',
		'width:1px;/*comment*/height:2px', 'width:1px; height:\v2px'] {
		assert simple_inline_block(params, text) == none
	}
	document.set_quirks_mode(.yes)
	assert simple_inline_block(params, 'width:1px') == none
}
