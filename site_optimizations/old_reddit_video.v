module main

import adblock
import fastsha256
import os
import platform

const disable_old_reddit_lazy_dash = os.getenv('VOX_DISABLE_OLD_REDDIT_LAZY_DASH') == '1'
const old_reddit_lazy_dash_diagnostics = os.getenv('VOX_OLD_REDDIT_LAZY_DASH_DIAGNOSTICS') == '1'
const old_reddit_video_bundle = 'https://www.redditstatic.com/videoplayer.k5Johj-p2l8.js'
const old_reddit_video_bundle_sha256 = '728f672dc82a19c44345b16f93b12a9b274e868544347fc41828fbdaafd44395'
const old_reddit_dash_entry_suffix = '},{},[5])'

fn old_reddit_video_bundle_matches(document_url string, script_url string, code string) bool {
	return !disable_old_reddit_lazy_dash && script_url == old_reddit_video_bundle
		&& code.len == 587640 && old_reddit_subreddit_listing(document_url) && adblock.is_enabled()
		&& fastsha256.hexhash(code) == old_reddit_video_bundle_sha256
}

// Browserify returns the bundle's require function. Suppress its eager module
// 5 entry and call it on the first access to the global that this module
// publishes. The lifecycle manager and RedditVideoPlayer follow the entry
// expression and still execute immediately in the script's original scope.
fn defer_old_reddit_dash_entry(code string) ?string {
	if !code.starts_with('!function ') { return none }
	entry_boundary := code.index(old_reddit_dash_entry_suffix + ',function(e){e.videoLifecycleManager=') or {
		return none
	}
	entry_end := entry_boundary + old_reddit_dash_entry_suffix.len
	return '(function(){var load=' + code[1..entry_end - '[5])'.len] + '[]);' + r'
if ("dashjs" in globalThis) { load(5); return; }
function initializeDash() {
    delete globalThis.dashjs;
    load(5);
}
Object.defineProperty(globalThis, "dashjs", {
    configurable: true,
    enumerable: true,
    get() { initializeDash(); return globalThis.dashjs; },
    set(value) { initializeDash(); globalThis.dashjs = value; }
});
})()' + code[entry_end..]
}

fn prepare_old_reddit_lazy_dash(document_url string, script_url string, code string) ?string {
	if !old_reddit_video_bundle_matches(document_url, script_url, code) { return none }
	// The worker's detached syntax retains the rewritten text until the
	// document takes it. The fetched response and disk entry keep their bytes.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	return defer_old_reddit_dash_entry(code)
}
