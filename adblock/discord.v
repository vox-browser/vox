module adblock

// The bundled no-xhr-if scriptlet covers only v9 Science XHR. Match at
// the network boundary so fetch, beacons and preloads get the same policy.
fn discord_filter_rule(request Request) ?string {
	if request.request_type in ['main_frame', 'sub_frame'] {
		return none
	}
	api := request.url.index('/api/') or { return none }
	host := ad_free_site_url_host(request.url) or { return none }
	if host.trim_right('.') !in ['discord.com', 'www.discord.com', 'canary.discord.com',
		'ptb.discord.com', 'discordapp.com', 'www.discordapp.com', 'canary.discordapp.com',
		'ptb.discordapp.com'] {
		return none
	}
	// The host parser accepts only http(s). The API prefix must start
	// at the first path delimiter, never inside a query or fragment.
	authority := if request.url.starts_with('https://') { 8 } else { 7 }
	for i in authority .. api {
		if request.url[i] in [`/`, `?`, `#`] { return none }
	}
	mut start := api + '/api/'.len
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
