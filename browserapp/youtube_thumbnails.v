module main

import browsersettings
import crypto.sha256
import os

struct YouTubeThumbnail {
	path  string
	image int
}

// A youtube.com-only proxy rule covers img.youtube.com but not i.ytimg.com.
// Prefer the covered host without waiting for a direct TLS timeout on each
// result. The resource loader still resolves each URL's own proxy policy.
fn youtube_thumbnail_hosts(settings browsersettings.Proxy) []string {
	if settings.url_for('https://img.youtube.com/') != ''
		&& settings.url_for('https://i.ytimg.com/') == '' {
		return ['img.youtube.com', 'i.ytimg.com']
	}
	return ['i.ytimg.com', 'img.youtube.com']
}

fn (mut app BrowserApp) youtube_thumbnail(address string) ?YouTubeThumbnail {
	resource := app.resource_cache[address] or { return none }
	if resource.error != '' || resource.adblock_replacement || resource.body == '' { return none }
	// V UI can open the original JPEG. Avoid exporting a second, PNG copy
	// through the favicon cache or requiring a GG texture for native chrome.
	$if vox_ui2 ? {
		path := os.join_path(browser_cache_root(), 'youtube-thumbnails', sha256.hexhash(resource.body) + '.jpg')
		if !os.is_file(path) {
			_ := browser_decode_raster_image_bytes(resource.body.bytes()) or { return none }
			if !try_write_browser_cache_entry(path, resource.body) { return none }
		}
		return YouTubeThumbnail{path, -1}
	} $else {
		image := app.bookmark_favicon_image(address) or { return none }
		path := app.browser_ui_icon_path(image.id, resource.body.bytes())
		if path == '' { return none }
		return YouTubeThumbnail{path, image.id}
	}
}

fn (mut app BrowserApp) poll_youtube_thumbnails(page &YouTubePage) {
	if app.youtube_thumbnails.len == page.videos.len { return }
	$if !vox_ui2 ? {
		if app.ctx == unsafe { nil } { return }
	}
	mut state := app.browser_ui()
	mut jobs := []ResourceFetchJob{}
	for video in page.videos {
		if video.id in app.youtube_thumbnails { continue }
		for index, host in page.thumbnail_hosts {
			address := 'https://${host}/vi/${video.id}/mqdefault.jpg'
			if address !in app.resource_cache {
				app.enqueue_background_resource(address, mut jobs)
				break
			}
			if thumbnail := app.youtube_thumbnail(address) {
				app.youtube_thumbnails[video.id] = thumbnail
				state.version++
				break
			}
			if index == page.thumbnail_hosts.len - 1 {
				app.youtube_thumbnails[video.id] = YouTubeThumbnail{}
			}
		}
	}
	app.start_background_resource_batch(jobs)
}
