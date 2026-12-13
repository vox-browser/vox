module main

import adblock
import os
import platform

// Query the document's filters synchronously at installation and script setup.
const retain_sync_document_filters = os.getenv('VOX_RETAIN_SYNC_DOCUMENT_FILTERS') != ''

// Installation asks the filter worker for the document's cosmetic CSS, and
// script setup asks for its scriptlets: about 2 and 1 ms of the drawing thread
// on Hacker News, partly waiting for the engine. Both answers are memoized by
// the document URL and surveyed tokens. While a page's render-blocking
// stylesheets load, a worker asks the same questions with the tokens of the
// discovery pass, so those calls usually find the answers. Different tokens
// only miss the memo, and the drawing thread queries as before.
fn prefetch_navigation_document_filters(discovery TokenizedNavigationPreloads) {
	if retain_sync_document_filters || discovery.document_url == ''
		|| !adblock.is_enabled_for_document(discovery.document_url) {
		return
	}
	persistent := platform.enter_persistent()
	address := discovery.document_url.clone()
	tokens := discovery.cosmetic_tokens.map(it.clone())
	platform.leave_persistent(persistent)
	spawn prefetch_document_filters(address, tokens)
}

fn prefetch_document_filters(address string, tokens []string) {
	scratch := platform.begin_thread_scratch('document filter prefetch')
	defer { scratch.finish() }
	_ := adblock.document_css(address, tokens) or { '' }
	_ := adblock.document_filters(address, []string{}) or { adblock.DocumentFilters{} }
}
