module main

import dom
import os

const disable_github_stylesheet_layout_reuse = os.getenv('VOX_DISABLE_GITHUB_STYLESHEET_LAYOUT_REUSE') != ''
const github_stylesheet_layout_diagnostics = os.getenv('VOX_GITHUB_STYLESHEET_LAYOUT_DIAGNOSTICS') != ''
// YouTube inserts its onepick and player sheets after the first layout. A
// whole-document restyle and box teardown for them cost ~110 ms per load.
const disable_youtube_stylesheet_layout_reuse = os.getenv('VOX_DISABLE_YOUTUBE_STYLESHEET_LAYOUT_REUSE') != ''

fn site_is_youtube_http_url(address dom.URL) bool {
	if address.scheme() !in ['http', 'https'] { return false }
	host := address.serialized_host().trim_right('.').to_lower()
	return host in ['youtube.com', 'www.youtube.com']
}

fn site_retains_layout_for_stylesheet_completion(address dom.URL) bool {
	return (!disable_github_stylesheet_layout_reuse && site_is_github_http_url(address))
		|| (!disable_youtube_stylesheet_layout_reuse && site_is_youtube_http_url(address))
}

// CSS's property invalidation determines which boxes must be rebuilt. Keeping
// the existing tree lets unaffected GitHub content retain its layout inputs
// while asynchronously installed module styles participate in the full cascade.
fn (mut app BrowserApp) complete_site_stylesheet_update() bool {
	if app.document == unsafe { nil }
		|| app.document.layout_root == unsafe { nil } || app.initial_layout_pending
		|| !site_retains_layout_for_stylesheet_completion(app.document.url) {
		return false
	}
	// Installing the link's CSSOM sheet already invalidates matching subjects,
	// inherited descendants and any broad @rule effects. Do not replace that
	// invalidation plan with a whole-document restyle for every lazy chunk.
	if !app.defer_javascript_layout_to_current_frame() {
		app.relayout(app.viewport_width, app.viewport_height + app.chrome_height())
	}
	if github_stylesheet_layout_diagnostics {
		eprintln('Vox site optimization: retained layout for stylesheet completion')
	}
	return true
}
