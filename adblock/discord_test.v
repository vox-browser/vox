module adblock

fn test_discord_network_filters() {
	previous := is_enabled()
	defer { set_enabled(previous) }
	set_enabled(true)
	for path in ['v9/science', 'v10/science?x=1', 'science/event.gif', 'v9/track/ott',
		'v10/quests/@me', 'v9/ads/ios-attributions/sign-payload',
		'v10/ads/creatives/42/preview/delivery-state', 'ads/creatives/preview/delivery-state',
		'metrics', 'v9/metrics/v2?batch=1'] {
		request := Request{url: 'https://discord.com/api/' + path, source_url: 'https://discord.com/',
			request_type: 'xmlhttprequest'}
		assert check(request).blocked
		set_enabled(false)
		assert !check(request).blocked
		set_enabled(true)
	}
	for url in ['https://discord.com/api/v9/users/@me','https://discord.com/api/v10/channels/42/messages',
		'https://discord.com/api/v9/adsense', 'https://discord.com/api/v10/metrics-report',
		'https://discord.com/api/v10/channels/42/metrics', 'https://discord.com/ads/quests',
		'https://discord.com/api/v9/tracks', 'https://discord.com.example/api/v9/science',
		'https://discord.com/?next=/api/science', 'https://discord.com/channels/quests'] {
		assert discord_filter_rule(Request{url: url}) == none
	}
}

fn test_discord_filters_require_a_root_api_route_and_exact_version() {
	for url in ['https://discord.com?next=/api/science', 'https://discord.com#/api/track',
		'https://discord.com/path/api/quests', 'https://discord.com/api/v/science',
		'https://discord.com/api/v10a/track', 'https://discord.com/api/v9',
		'https://discord.com/api/', 'https://discord.com/api/v9/',
		'https://discord.com@other.example/api/science', 'https://ptb.discordapp.com.example/api/track'] {
		assert discord_filter_rule(Request{url: url}) == none, url
	}
	for url in ['https://CANARY.discordapp.com:443/api/v10/science?batch=1',
		'https://ptb.discordapp.com/api/track/ott', 'https://www.discordapp.com/api/v9/quests#active',
		'https://discord.com./api/science', 'https://canary.discord.com/api/v10/metrics/v2',
		'https://discord.com/api/ads/creatives/preview/delivery-state'] {
		for kind in ['ping', 'script', 'xmlhttprequest'] {
			assert discord_filter_rule(Request{url: url, request_type: kind}) != none, url
		}
		for kind in ['main_frame', 'sub_frame'] {
			assert discord_filter_rule(Request{url: url, request_type: kind}) == none, url
		}
	}
}

fn test_discord_sentry_bootstrap_and_reporting_tunnel() {
	previous := is_enabled()
	defer { set_enabled(previous) }
	for path in ['assets/sentry.6866adfc21f32cfa.js?next=/api/x', 'assets/sentry.js',
		'error-reporting-proxy/web#report'] {
		request := Request{url: 'https://discord.com/' + path, source_url: 'https://discord.com/',
			request_type: if path.starts_with('assets/') { 'script' } else { 'xmlhttprequest' }}
		set_enabled(true)
		assert check(request).blocked
		assert discord_filter_rule(Request{...request, request_type: 'main_frame'}) == none
		set_enabled(false)
		assert !check(request).blocked
	}
	for address in ['https://discord.com/assets/sentry.notes.js', 'https://discord.com/assets/sentry.ab.js.map',
		'https://discord.com/assets/sentry..js', 'https://discord.com/assets/web.6866adfc21f32cfa.js',
		'https://discord.com/?next=/assets/sentry.js', 'https://other.example/assets/sentry.js',
		'https://discord.com/error-reporting-proxy/websocket', 'https://discord.com/x/error-reporting-proxy/web'] {
		assert discord_filter_rule(Request{url: address}) == none, address
	}
}
