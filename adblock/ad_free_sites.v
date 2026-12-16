module adblock

import os

// Sites that show no ads and that no rule in the bundled filter lists
// addresses (adblock/lists/*.txt mention them only in comments). Their pages
// skip the filter engine: no request or response checks, cosmetic filters
// or scriptlets, and a launch onto one does not start the filter worker.
// A host matches exactly; its subdomains are separate sites. Only add a site
// whose pages load no third-party resources the lists would block, and check
// the lists for rules naming it first: Wikipedia, for example, has no ads but
// EasyPrivacy blocks its analytics beacons.
pub const ad_free_site_hosts = [
	'news.ycombinator.com',
	'lobste.rs',
]

// VOX_AD_FREE_SITES=host,host adds hosts to the list for this process.
// VOX_FILTER_AD_FREE_SITES=1 filters the listed sites like any other.
const extra_ad_free_site_hosts = os.getenv('VOX_AD_FREE_SITES').split(',').map(it.trim_space().to_lower()).filter(it != '')
const filter_ad_free_sites = os.getenv('VOX_FILTER_AD_FREE_SITES') != ''

// Whether `url` is an http(s) page on a listed ad-free site.
pub fn is_ad_free_site(url string) bool {
	if filter_ad_free_sites { return false }
	host := ad_free_site_url_host(url) or { return false }
	return host in ad_free_site_hosts || host in extra_ad_free_site_hosts
}

// Whether the filter engine applies to the page at `document_url`.
pub fn is_enabled_for_document(document_url string) bool {
	return is_enabled() && !is_ad_free_site(document_url)
		&& !is_tracking_protection_excepted(document_url)
}

// A navigation is judged by where it goes, so each redirect hop away from
// an ad-free site is checked; any other request by the page that makes it.
fn request_is_on_ad_free_site(request Request) bool {
	if request.request_type == 'main_frame' || request.request_type == 'sub_frame' {
		return is_ad_free_site(request.url)
	}
	return is_ad_free_site(request.source_url)
}

// The lowercase host of an http(s) URL, without user information or port.
fn ad_free_site_url_host(url string) ?string {
	start := if url.starts_with('https://') {
		8
	} else if url.starts_with('http://') {
		7
	} else {
		return none
	}
	mut end := start
	for end < url.len && url[end] != `/` && url[end] != `?` && url[end] != `#` {
		end++
	}
	mut authority := url[start..end]
	if at := authority.last_index('@') {
		authority = authority[at + 1..]
	}
	if authority.starts_with('[') {
		if close := authority.index(']') {
			authority = authority[..close + 1]
		}
	} else if colon := authority.last_index(':') {
		authority = authority[..colon]
	}
	if authority == '' { return none }
	return authority.to_lower()
}
