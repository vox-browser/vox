module css

import dom

fn test_shared_declaration_sources_outlive_cached_syntax_and_each_document() {
	$if prealloc {
		mut first_document := dom.Document.create(dom.url_about_blank())
		mut second_document := dom.Document.create(dom.url_about_blank())
		first_document.enable_native_storage()
		second_document.enable_native_storage()
		defer {
			first_document.release_native_storage()
			second_document.release_native_storage()
		}
		source := '/*' + 'padding'.repeat(2400) + '*/' +
			'@media screen { .probe { width: 1/**/px; background: url(../image.png); --word: "a\\20 b"; } .other { width: 12px !important; } }'
		mut first_owner := first_document.enter_native_storage()
		first_context := ParsingParams{document: first_document}
		first_url := 'https://shared-sources-one.test/a/first.css'
		cold := parse_css_stylesheet_in_workspace(first_context, source, first_url, none, true)
		first := parse_css_stylesheet_in_workspace(first_context, source, first_url, none, true)
		again := parse_css_stylesheet_in_workspace(first_context, source, first_url, none, true)
		first_owner.finish()
		mut second_owner := second_document.enter_native_storage()
		second_url := 'https://shared-sources-two.test/b/second.css'
		second := parse_css_stylesheet_in_workspace(ParsingParams{document: second_document},
			source, second_url, none, true)
		second_owner.finish()

		cold_style := cold.css_rules().rules[0].css_rules()?.rules[0].declaration()?
		first_style := first.css_rules().rules[0].css_rules()?.rules[0].declaration()?
		again_style := again.css_rules().rules[0].css_rules()?.rules[0].declaration()?
		second_style := second.css_rules().rules[0].css_rules()?.rules[0].declaration()?
		other_style := second.css_rules().rules[0].css_rules()?.rules[1].declaration()?
		cold_sources := cold_style.deferred_declarations_?.source_declarations
		first_sources := first_style.deferred_declarations_?.source_declarations
		assert voidptr(cold_sources.data) != voidptr(first_sources.data)
		assert voidptr(first_sources.data) == voidptr(again_style.deferred_declarations_?.source_declarations.data)
		assert voidptr(first_sources.data) == voidptr(second_style.deferred_declarations_?.source_declarations.data)
		assert voidptr(first_sources.data) != voidptr(other_style.deferred_declarations_?.source_declarations.data)
		assert voidptr(first_style) != voidptr(again_style)
		assert voidptr(first_style) != voidptr(second_style)

		entry := stylesheet_rule_cache_.lookup(source) or { panic('missing rule syntax') }
		payload := entry.deferred_sources_.source_storage.arena
		entry.release()
		release_unused_stylesheet_rule_syntax()
		assert payload.usage().used > 0
		assert !stylesheet_rule_cache_.contains(source)
		assert first_sources[0].text() == '1/**/px'

		first_owner = first_document.enter_native_storage()
		assert first_style.get_property(.background_image)?.value.base_url? == first_url
		mut edited := unsafe { &CSSStyleProperties(first_style) }
		edited.set_property('width', '16px', '')!
		assert again_style.get_property_value('width') == ''
		first_owner.finish()
		first_document.finalize()
		first_document.release_native_storage()
		assert payload.usage().used > 0

		second_owner = second_document.enter_native_storage()
		assert second_style.get_property(.background_image)?.value.base_url? == second_url
		assert second_style.get_property_value('width') == ''
		assert second_style.get_property_value('--word') == '"a\\20 b"'
		assert other_style.get_property_value('width') == '12px'
		assert other_style.get_property_priority('width') == 'important'
		second_owner.finish()
		second_document.finalize()
		second_document.release_native_storage()
		assert payload.usage().used == 0
	}
}
