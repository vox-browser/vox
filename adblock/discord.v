module adblock

// The bundled no-xhr-if scriptlet covers only v9 Science XHR. Match at
// the network boundary so fetch, beacons and preloads get the same policy.
fn discord_filter_rule(request Request) ?string {
	if request.request_type in ['main_frame', 'sub_frame'] || !request.url.contains('/api/') {
		return none
	}
	host := ad_free_site_url_host(request.url) or { return none }
	if host.trim_right('.') !in ['discord.com', 'www.discord.com', 'canary.discord.com',
		'ptb.discord.com', 'discordapp.com'] {
		return none
	}
	path := request.url.all_after('://').all_after('/').all_before('?').all_before('#')
	if !path.starts_with('api/') { return none }
	mut route := path[4..]
	version := route.all_before('/')
	if version.len > 1 && version[0] == `v` && version[1..].bytes().all(it.is_digit()) {
		route = route.all_after('/')
	}
	return match route.all_before('/') {
		'science' { 'Discord Science telemetry' }
		'track' { 'Discord tracking' }
		'quests' { 'Discord sponsored quests' }
		else { none }
	}
}
