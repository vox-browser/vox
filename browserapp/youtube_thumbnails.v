module main

import crypto.sha256
import os

struct YouTubeThumbnail {
	path  string
	image int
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
		// The two hosts can have different browser proxy routes. Use the
		// alternate only if the first response fails or cannot be decoded.
		for host in ['i.ytimg.com', 'img.youtube.com'] {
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
			if host == 'img.youtube.com' { app.youtube_thumbnails[video.id] = YouTubeThumbnail{} }
		}
	}
	app.start_background_resource_batch(jobs)
}
