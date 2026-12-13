module main

import adblock
import browserjs
import dom
import fastsha256
import os

const disable_old_reddit_listing_telemetry_policy = os.getenv('VOX_DISABLE_OLD_REDDIT_LISTING_TELEMETRY_POLICY') == '1'
const old_reddit_listing_telemetry_diagnostics = os.getenv('VOX_OLD_REDDIT_LISTING_TELEMETRY_DIAGNOSTICS') == '1'
const reviewed_old_reddit_core = 'https://www.redditstatic.com/reddit.en.nBLA_HYpm1I.js'
const reviewed_old_reddit_core_size = 598332
const reviewed_old_reddit_core_sha256 = '6c85e8559258a34ccd04121ebbf4cde2de609d37a3c47aa89a5ec69faf3c4f3e'

fn old_reddit_subreddit_listing(address string) bool {
	prefix := 'https://old.reddit.com/r/'
	if !address.starts_with(prefix) { return false }
	path_name := address[prefix.len..].all_before('?').all_before('#')
	name := if path_name.ends_with('/') { path_name[..path_name.len - 1] } else { path_name }
	if name == '' { return false }
	for ch in name {
		if !(ch >= `a` && ch <= `z`) && !(ch >= `A` && ch <= `Z`)
			&& !(ch >= `0` && ch <= `9`) && ch != `_` { return false }
	}
	return true
}

// The reviewed bundle uses these entry points to build and submit analytics
// events and to schedule cookie-name observations. Keep their callable shape
// for the later startup bundle, which also initializes the functional UI.
const old_reddit_listing_telemetry_policy = r'(function () {
    const reddit = globalThis.r;
    if (!reddit || !reddit.analyticsV2 || typeof reddit.analyticsV2.sendEvent !== "function") return false;
    reddit.analyticsV2.sendEvent = function (source, action, noun, fields, properties) {};
    if (typeof reddit.initCookieMonitor === "function") reddit.initCookieMonitor = function () {};
    return true;
})();'

fn apply_old_reddit_listing_telemetry_policy(document &dom.Document, source browserjs.ScriptSource,
	runtime &browserjs.Runtime) ! {
	if disable_old_reddit_listing_telemetry_policy || source.url != reviewed_old_reddit_core
		|| source.source_type != .script || source.external_element == none
		|| source.code.len != reviewed_old_reddit_core_size || !adblock.is_enabled()
		|| !old_reddit_subreddit_listing(document.url.serialize())
		|| !compact_document_can_run_script(document)
		|| fastsha256.hexhash(source.code) != reviewed_old_reddit_core_sha256 { return }
	// Apply after this exact bundle registers its functions. The original
	// bytes still use the ordinary network, preload and compile caches.
	applied := runtime.evaluate_host(old_reddit_listing_telemetry_policy)!
	if old_reddit_listing_telemetry_diagnostics && applied == 'true' {
		eprintln('VOX_OLD_REDDIT_LISTING_TELEMETRY suppressed reviewed analytics entry points')
	}
}
