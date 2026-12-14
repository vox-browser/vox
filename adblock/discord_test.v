module adblock

fn test_discord_network_filters() {
	previous := is_enabled()
	defer { set_enabled(previous) }
	set_enabled(true)
	for path in ['v9/science', 'v10/science?x=1', 'science/event.gif', 'v9/track/ott',
		'v10/quests/@me'] {
		request := Request{url: 'https://discord.com/api/' + path, source_url: 'https://discord.com/',
			request_type: 'xmlhttprequest'}
		assert check(request).blocked
		set_enabled(false)
		assert !check(request).blocked
		set_enabled(true)
	}
	for url in ['https://discord.com/api/v9/users/@me','https://discord.com/api/v10/channels/42/messages',
		'https://discord.com/api/v9/tracks', 'https://discord.com.example/api/v9/science',
		'https://discord.com/?next=/api/science', 'https://discord.com/channels/quests'] {
		assert discord_filter_rule(Request{url: url}) == none
	}
}
