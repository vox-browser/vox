module main

import adblock
import css
import dom

// A listed ad-free site's document gets no adblock stylesheet, and its IDs
// and classes are not surveyed for cosmetic filters.
fn test_ad_free_site_document_skips_cosmetic_survey() {
	previous := adblock.is_enabled()
	adblock.set_enabled(true)
	defer { adblock.set_enabled(previous) }
	mut document := parse_browser_navigation_document('<!doctype html><body><div id="hnmain" class="ad-banner"></div></body>',
		dom.URL{value: 'https://news.ycombinator.com/news'}, none)
	mut cache := BrowserAdblockTokenCache{}
	defer { cache.release(); document.finalize() }
	assert browser_document_is_ad_free(document)
	assert cache.document_css(document)! == ''
	assert !cache.valid && cache.tokens.len == 0
	install_browser_adblock_styles_with_tokens(document, '', mut cache)!
	scope := css.style_scope_for_dom_node(unsafe { &dom.Node(document) })
	assert !(scope.user_style_source or { '' }).contains('/* vox-adblock-start */')
	mut other := parse_browser_navigation_document('<!doctype html><body><div class="ad-banner"></div></body>',
		dom.URL{value: 'https://www.theverge.com/'}, none)
	defer { other.finalize() }
	assert !browser_document_is_ad_free(other)
}
