module main

import browsersettings

fn test_youtube_thumbnail_hosts_prefer_the_proxy_covered_domain() {
	standard := ['i.ytimg.com', 'img.youtube.com']
	assert youtube_thumbnail_hosts(browsersettings.Proxy{}) == standard
	assert youtube_thumbnail_hosts(browsersettings.Proxy{ enabled: true }) == standard
	assert youtube_thumbnail_hosts(browsersettings.Proxy{ enabled: true, sites: 'ytimg.com' }) == standard
	assert youtube_thumbnail_hosts(browsersettings.Proxy{ enabled: true, sites: 'www.youtube.com' }) == standard
	assert youtube_thumbnail_hosts(browsersettings.Proxy{ enabled: true, sites: 'youtube.com' }) == [
		'img.youtube.com',
		'i.ytimg.com',
	]
}

$if vox_ui2 ? {
	fn test_proxied_youtube_thumbnail_failure_waits_for_alternate_host() {
		hosts := youtube_thumbnail_hosts(browsersettings.Proxy{ enabled: true, sites: 'youtube.com' })
		id := 'jNQXAC9IVRw'
		page := &YouTubePage{ thumbnail_hosts: hosts, videos: [YouTubeVideo{ id: id }] }
		mut app := &BrowserApp{}
		first := 'https://img.youtube.com/vi/${id}/mqdefault.jpg'
		second := 'https://i.ytimg.com/vi/${id}/mqdefault.jpg'
		app.resource_cache[first] = PreloadedResource{ url: first, error: 'unavailable' }
		app.background_resource_pending[second] = true
		app.poll_youtube_thumbnails(page)
		assert id !in app.youtube_thumbnails
		app.background_resource_pending.delete(second)
		app.resource_cache[second] = PreloadedResource{ url: second, error: 'unavailable' }
		app.poll_youtube_thumbnails(page)
		assert id in app.youtube_thumbnails
		assert app.youtube_thumbnails[id].path == ''
	}
}
