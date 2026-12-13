module main

import dom

// Old Reddit's main stylesheet and selector lists fit the bounded fetch-worker
// staging cache. The document still owns CSSOM conversion and cascade.
fn site_prefers_worker_stylesheet_selectors(source_url string) bool {
	address := dom.dom_url_parse(source_url, dom.url_about_blank(), 'UTF-8') or { return false }
	return address.scheme() == 'https' && address.serialized_host() == 'old.reddit.com'
}
