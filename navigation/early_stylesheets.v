module main

import browsernet
import mimesniff
import os

// Bound the scan before publishing the main-resource response. Full listing
// pages such as Old Reddit can put their stylesheet links in the first few
// kilobytes while carrying several hundred kilobytes of markup.
const max_early_stylesheet_markup_bytes = 512 * 1024
const collect_all_early_navigation_resources = os.getenv('VOX_EARLY_NAVIGATION_COLLECT_ALL_RESOURCES') == '1'

struct NavigationStylesheetPreloads {
	count   int
	results chan PreloadedResource
	classic_scripts ?&NavigationClassicScriptPreloads
	classic_script_urls []string
}

// Run the normal stylesheet preload batch on the fetch thread while the first
// native window opens. Only the tokenized path avoids building a detached DOM
// or needing the viewport. A failed eligibility check leaves discovery to the
// navigation owner as usual.
fn start_early_navigation_stylesheets(loaded LoadedPage, policy BrowserScriptPolicy,
	scope &browsernet.RequestScope, preparse_libjs bool) ?NavigationStylesheetPreloads {
	if policy == .disabled || scope.is_cancelled() || loaded.markup.len > max_early_stylesheet_markup_bytes
		|| !browser_scripting_enabled(loaded.url, policy) {
		return none
	}
	if !loaded.url.starts_with('http://') && !loaded.url.starts_with('https://') { return none }
	mime := mimesniff.MimeType.parse(loaded.content_type) or { return none }
	if mime.essence() != 'text/html' { return none }
	discovery := tokenized_navigation_preloads(loaded,
		stylesheets_only: !collect_all_early_navigation_resources
		prefetch_classic_scripts: initial_classic_script_preloads_allowed(loaded)) or { return none }
	urls := if collect_all_early_navigation_resources {
		discovery.urls.filter(discovery.types[it] == 'stylesheet')
	} else {
		discovery.urls
	}
	mut pending := PendingPagePreload{
		loaded:   loaded
		requests: scope
		results:  chan PreloadedResource{cap: urls.len}
	}
	queue_navigation_preloads(mut pending, urls, discovery.types, map[string]PreloadedResource{})
	// Overlap the lookahead with stylesheet I/O and parsing when this
	// navigation can fit both batches within the transport's request budget.
	// A larger stylesheet batch keeps its existing head start.
	classic_script_urls := discovery.classic_scripts
	classic_scripts := if pending.remaining + classic_script_urls.len <= max_concurrent_resource_fetches {
		start_initial_classic_script_preloads(classic_script_urls, loaded.url, scope, preparse_libjs)
	} else {
		none
	}
	return NavigationStylesheetPreloads{
		count: pending.remaining
		results: pending.results
		classic_scripts: classic_scripts
		classic_script_urls: if classic_scripts == none { classic_script_urls } else { []string{} }
	}
}
