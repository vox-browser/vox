module main

import browserjs
import dom

fn test_old_reddit_telemetry_scope_is_a_subreddit_listing() {
	for address in ['https://old.reddit.com/r/UkraineRussiaReport/',
		'https://old.reddit.com/r/Test_12?count=25#nav'] {
		assert old_reddit_subreddit_listing(address), address
	}
	for address in ['https://old.reddit.com/login/', 'https://old.reddit.com/r/',
		'https://old.reddit.com/r/Test/comments/id/title/', 'https://www.reddit.com/r/Test/',
		'https://old.reddit.com.evil.test/r/Test/', 'https://old.reddit.com:8443/r/Test/',
		'https://old.reddit.com@evil.test/r/Test/', 'http://old.reddit.com/r/Test/'] {
		assert !old_reddit_subreddit_listing(address), address
	}
}

fn test_old_reddit_telemetry_policy_leaves_ui_and_consent_initialization_callable() {
	mut document := parse_browser_navigation_document('<!doctype html><script src="${reviewed_old_reddit_core}"></script>',
		dom.URL{value: 'https://old.reddit.com/r/Test/'}, none)
	defer { document.finalize() }
	external_script := document.create_element('script')!
	for engine in [browserjs.Engine.libjs, browserjs.Engine.javascriptcore] {
		mut runtime := browserjs.Runtime.create_with_engine(engine)
		defer { runtime.close() }
		assert runtime.evaluate_host(old_reddit_listing_telemetry_policy)! == 'false'
		runtime.evaluate_host(r'globalThis.state = [];
            globalThis.r = {
                analyticsV2: { sendEvent: function () { state.push("analytics"); }, eventsFired: [] },
                initCookieMonitor: function () { state.push("cookie observer"); },
                access: { init: function () { state.push("access"); } }
            };
            globalThis.OneTrust = { initialize: function () { state.push("consent"); } };')!
		apply_old_reddit_listing_telemetry_policy(document, browserjs.ScriptSource{
			url:              reviewed_old_reddit_core
			code:             ' '.repeat(reviewed_old_reddit_core_size)
			external_element: external_script
		}, runtime)!
		assert runtime.evaluate_host('r.analyticsV2.sendEvent(); state.join(",")')! == 'analytics'
		assert runtime.evaluate_host(old_reddit_listing_telemetry_policy)! == 'true'
		assert runtime.evaluate_host('r.analyticsV2.sendEvent(); r.initCookieMonitor(); r.access.init(); OneTrust.initialize(); state.join(",")')! == 'analytics,access,consent'
		assert runtime.evaluate_host('String(r.analyticsV2.sendEvent.length) + ":" + r.analyticsV2.eventsFired.length')! == '5:0'
	}
}
