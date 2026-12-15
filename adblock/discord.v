module adblock

// The bundled no-xhr-if scriptlet covers only v9 Science XHR. Match at
// the network boundary so fetch, beacons and preloads get the same policy.
fn discord_filter_rule(request Request) ?string {
	if request.request_type in ['main_frame', 'sub_frame'] {
		return none
	}
	// Require a root path, never an embedded URL in a query or fragment.
	mut path := if request.url.starts_with('https://') { 8 } else if request.url.starts_with('http://') { 7 } else { return none }
	for path < request.url.len && request.url[path] !in [`/`, `?`, `#`] { path++ }
	// Borrow only for these prefix checks while the request is alive.
	tail := request.url.substr_unsafe(path, request.url.len)
	api := tail.starts_with('/api/')
	if !api && !tail.starts_with('/assets/sentry.') && !tail.starts_with('/error-reporting-proxy/web') {
		return none
	}
	host := ad_free_site_url_host(request.url) or { return none }
	if host.trim_right('.') !in ['discord.com', 'www.discord.com', 'canary.discord.com',
		'ptb.discord.com', 'discordapp.com', 'www.discordapp.com', 'canary.discordapp.com',
		'ptb.discordapp.com'] {
		return none
	}
	if !api {
		mut stop := path
		for stop < request.url.len && request.url[stop] !in [`?`, `#`] { stop++ }
		resource := request.url[path..stop]
		if resource == '/error-reporting-proxy/web' { return 'Discord error reporting' }
		if resource == '/assets/sentry.js' { return 'Discord Sentry script' }
		prefix := '/assets/sentry.'
		if resource.starts_with(prefix) && resource.ends_with('.js') && resource.len > prefix.len + 3 {
			for i in prefix.len .. resource.len - 3 {
				if !resource[i].is_hex_digit() { return none }
			}
			return 'Discord Sentry script'
		}
		return none
	}
	mut start := path + '/api/'.len
	if start < request.url.len && request.url[start] == `v` {
		mut end := start + 1
		for end < request.url.len && request.url[end].is_digit() { end++ }
		if end == start + 1 || end == request.url.len || request.url[end] != `/` { return none }
		start = end + 1
	}
	mut end := start
	for end < request.url.len && request.url[end] !in [`/`, `?`, `#`] { end++ }
	return match request.url[start..end] {
		'ads' { 'Discord advertising' }
		'metrics' { 'Discord client metrics' }
		'science' { 'Discord Science telemetry' }
		'track' { 'Discord tracking' }
		'quests' { 'Discord sponsored quests' }
		else { none }
	}
}
