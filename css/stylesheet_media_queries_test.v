module css

import dom

fn test_repeated_stylesheet_media_queries_share_syntax_and_keep_rule_state() {
	sheet := parse_css_stylesheet_with_parser('
		@media (min-width: 600px), print { .first {} }
		@layer outer { @media (min-width: 600px), print { .second {} } }
	', none)
	mut first := sheet.rules.rules[0].media or { panic('first media list') }
	layer_children := sheet.rules.rules[1].css_rules() or { panic('layer rules') }
	mut second := layer_children.rules[0].media or { panic('second media list') }
	assert voidptr(first) != voidptr(second)
	assert first.media.data != second.media.data
	assert first.media_text() == second.media_text()

	parsed := first.media[0].parsed_query_ or { panic('first parsed condition') }
	second_parsed := second.media[0].parsed_query_ or { panic('second parsed condition') }
	$if prealloc {
		assert (voidptr(parsed) == voidptr(second_parsed)) == !disable_stylesheet_media_query_reuse
	} $else {
		assert voidptr(parsed) != voidptr(second_parsed)
	}

	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.set_browsing_context(&dom.BrowsingContext{active_document_: document})
	document.set_viewport_rect(dom.Rect{0, 0, 400, 600})
	assert !first.evaluate(document)
	document.set_viewport_rect(dom.Rect{0, 0, 800, 600})
	assert second.evaluate(document)
	assert !first.matches()
	first.set_media_text('(orientation: portrait)')
	assert !first.evaluate(document)
	assert second.evaluate(document)
	assert second.length() == 2
	assert voidptr(second.media[0].parsed_query_?) == voidptr(second_parsed)
}

fn test_stylesheet_media_query_reuse_preserves_single_rule_serialization() {
	for text in ['', 'screen and (width >= 2em), not print', '(unknown-feature: 1px)', 'not (width)'] {
		source := '@media ${text} { .sample {} }'
		sheet := parse_css_stylesheet_with_parser(source + source, none)
		ordinary := parse_css_rule_with_params(ParsingParams{}, source) or { panic(source) }
		assert sheet.rules.rules.len == 2
		for rule in sheet.rules.rules {
			assert rule.serialized() == ordinary.serialized()
		}
	}
}
