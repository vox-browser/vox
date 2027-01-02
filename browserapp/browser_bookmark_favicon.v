module main

import browsernet
import crypto.sha256
import dom
import gg
import optimizedsites
import os
import platform
import sokol.gfx
import time

// Diagnostic control: route bookmark favicons back through the ordinary
// document image path, whose redirect revalidation re-enters a synchronous
// network fetch from the frame callback. Used only to measure the async fix.
const disable_async_bookmark_favicons = os.getenv('VOX_DISABLE_ASYNC_BOOKMARK_FAVICONS') != ''

// Window-wide bookmark favicon cache shared across tabs and navigations.
@[heap]
struct BookmarkFaviconCache {
mut:
	// Deriving an icon URL parses URL records. Memoize by the bookmark's raw
	// address, including rejected addresses, rather than repeating that work
	// in every native frame callback.
	urls map[string]string
	// Decoded icon per favicon address, or -1 once an address is known to
	// supply no usable icon. Chrome never retries a failed icon during a frame.
	image_ids map[string]int
	// Exported PNG path per decoded gg.Image ID.
	icon_paths map[int]string
	// Retained remote favicon responses and in-flight requests owned by the
	// window rather than any single document session.
	resources map[string]PreloadedResource
	pending   map[string]bool
	results   chan PreloadedResource
	scope     ?&browsernet.RequestScope
}

fn (app &BrowserApp) bookmark_favicon_cache() &BookmarkFaviconCache {
	mut owner := app.application
	if owner == unsafe { nil } {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut mutable_app := unsafe { &BrowserApp(app) }
		mutable_app.application = new_app()
		owner = mutable_app.application
	}
	if owner.bookmark_favicons != unsafe { nil } { return owner.bookmark_favicons }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owner.bookmark_favicons = &BookmarkFaviconCache{
		results: chan PreloadedResource{cap: max_cached_resources}
	}
	return owner.bookmark_favicons
}

fn (mut app BrowserApp) poll_bookmark_favicon_results() bool {
	if app.application == unsafe { nil } || app.application.bookmark_favicons == unsafe { nil } {
		return false
	}
	mut cache := app.application.bookmark_favicons
	if cache.results.len == 0 { return false }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut received := false
	for cache.results.len > 0 {
		select {
			resource := <-cache.results {
				cache.pending.delete(resource.url)
				cache.resources[resource.url.clone()] = resource
				received = true
			}
			else {
				break
			}
		}
	}
	return received
}

fn (mut app BrowserApp) enqueue_bookmark_favicon_resource(address string, mut jobs []ResourceFetchJob) {
	mut cache := app.bookmark_favicon_cache()
	if address in cache.resources || address in cache.pending { return }
	if app.application != unsafe { nil } && app.application.closed { return }
	persistent := platform.enter_persistent()
	owned_url := address.clone()
	cache.pending[owned_url] = true
	platform.leave_persistent(persistent)
	jobs << ResourceFetchJob{ url: owned_url, request_type: 'image' }
}

fn (mut app BrowserApp) start_bookmark_favicon_batch(jobs []ResourceFetchJob) {
	if jobs.len == 0 { return }
	if app.application != unsafe { nil } && app.application.closed { return }
	mut cache := app.bookmark_favicon_cache()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	scope := cache.scope or {
		created := browsernet.new_request_scope()
		cache.scope = created
		created
	}
	// Pass an empty source_url so bookmark favicons are requested in their own
	// origin context rather than as third-party subresources of the active tab.
	spawn_resource_fetch_workers_with_scope(jobs, '', true, cache.results, scope)
}

fn (app &BrowserApp) process_tab_bookmark_icon_path(address string) string {
	if !app.process_tabs() || app.tabs.session.folder == '' { return '' }
	return os.join_path(app.tabs.session.folder, 'bookmark-icons', sha256.hexhash(address) + '.png')
}

fn (app &BrowserApp) publish_session_bookmark_icon(address string, exported_path string) {
	if !address.starts_with('http://') && !address.starts_with('https://') { return }
	target := app.process_tab_bookmark_icon_path(address)
	if target == '' || exported_path == '' || bookmark_icon_file_valid(target) { return }
	bytes := os.read_bytes(exported_path) or { return }
	if bytes.len == 0 { return }
	os.mkdir_all(os.dir(target)) or { return }
	temporary_path := '${target}.${os.getpid()}.${time.sys_mono_now()}.tmp'
	os.write_file_array(temporary_path, bytes) or { return }
	platform.atomic_replace_file(temporary_path, target) or {
		os.rm(temporary_path) or {}
	}
}

fn (app &BrowserApp) publish_session_bookmark_favicons() {
	if !app.process_tabs() || app.application == unsafe { nil }
		|| app.application.bookmark_favicons == unsafe { nil } {
		return
	}
	scratch := platform.begin_thread_scratch('publish session bookmark icons')
	defer { scratch.finish() }
	cache := app.application.bookmark_favicons
	for address, image_id in cache.image_ids {
		if image_id < 0 { continue }
		if path := cache.icon_paths[image_id] {
			app.publish_session_bookmark_icon(address, path)
		}
	}
}

fn (app &BrowserApp) read_session_bookmark_icon(address string) ?([]u8, &dom.Bitmap_) {
	session_path := app.process_tab_bookmark_icon_path(address)
	if session_path == '' || !os.is_file(session_path) { return none }
	bytes := os.read_bytes(session_path) or { return none }
	bitmap := browser_decode_raster_image_bytes(bytes) or { return none }
	if !bookmark_favicon_bitmap_visible(bitmap) { return none }
	return bytes, bitmap
}

// Ignore third-party errored or adblock-replaced entries in the active
// document's cache so another page's filtering never poisons window-wide icons.
fn bookmark_favicon_page_resource(app &BrowserApp, address string) ?PreloadedResource {
	resource := app.resource_cache[address] or { return none }
	if (resource.error != '' || resource.adblock_replacement)
		&& resource.source_url != '' && resource.source_url != address {
		return none
	}
	return resource
}

fn (app &BrowserApp) remember_missing_bookmark_favicon(address string) {
	mut cache := app.bookmark_favicon_cache()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	cache.image_ids[address.clone()] = -1
}

fn bookmark_favicon_bitmap_visible(bitmap &dom.Bitmap_) bool {
	if bitmap == unsafe { nil } || bitmap.width <= 0 || bitmap.height <= 0
		|| bitmap.pitch < bitmap.width * 4 || bitmap.data.len < bitmap.height * bitmap.pitch {
		return false
	}
	for y in 0 .. bitmap.height {
		row := y * bitmap.pitch
		for x in 0 .. bitmap.width {
			if bitmap.data[row + x * 4 + 3] != 0 { return true }
		}
	}
	return false
}

fn bookmark_favicon_image_drawable(ctx &gg.Context, image &gg.Image) bool {
	if !image.ok || image.width <= 0 || image.height <= 0 { return false }
	if !ctx.native_rendering && gfx.is_valid() {
		return image.simg_ok && image.simg.id != 0
	}
	return true
}

fn browser_bookmark_favicon_url(address string) string {
	bundled := optimizedsites.favicon_data_url(address)
	if bundled != '' { return bundled }
	page_url := dom.dom_url_parse(address, dom.url_about_blank(), 'UTF-8') or { return '' }
	if page_url.scheme() !in ['http', 'https'] || !browser_new_tab_allows_favicon_url(page_url) { return '' }
	return (dom.dom_url_parse('/favicon.ico', page_url, 'UTF-8') or { return '' }).serialize()
}

fn (app &BrowserApp) cached_browser_bookmark_favicon_url(address string) string {
	mut cache := app.bookmark_favicon_cache()
	if resolved := cache.urls[address] { return resolved }
	scratch := platform.begin_thread_scratch('bookmark favicon URL')
	defer { scratch.finish() }
	resolved := browser_bookmark_favicon_url(address)
	scratch.leave()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	owned := resolved.clone()
	cache.urls[address.clone()] = owned
	return owned
}

// Bookmark icons are browser chrome that every frame callback consults. This
// lookup never performs synchronous network work: a remote icon is requested
// once in the background, decoded from the retained response when it arrives,
// validated for visible pixels and PNG export, and remembered as absent after
// an error, blank image, or undecodable body.
fn (mut app BrowserApp) bookmark_favicon_image(address string) ?&gg.Image {
	mut jobs := []ResourceFetchJob{}
	image := app.bookmark_favicon_image_with_jobs(address, mut jobs)
	app.start_bookmark_favicon_batch(jobs)
	return image
}

fn (mut app BrowserApp) bookmark_favicon_image_with_jobs(address string, mut jobs []ResourceFetchJob) ?&gg.Image {
	if app.ctx == unsafe { nil } { return none }
	app.poll_bookmark_favicon_results()
	mut cache := app.bookmark_favicon_cache()
	if image_id := cache.image_ids[address] {
		if image_id < 0 { return none }
		mut image := app.ctx.get_cached_image_by_idx(image_id)
		if !app.ctx.native_rendering && gfx.is_valid() && image.ok && !image.simg_ok {
			image.init_sokol_image()
		}
		if bookmark_favicon_image_drawable(app.ctx, image) { return image }
		return none
	}
	work := platform.begin_thread_scratch('bookmark favicon decode')
	defer { work.finish() }
	mut bytes := []u8{}
	mut bitmap := unsafe { &dom.Bitmap_(nil) }
	mut from_session := false
	if address.starts_with('http://') || address.starts_with('https://') {
		if session_bytes, session_bitmap := app.read_session_bookmark_icon(address) {
			bytes = unsafe { session_bytes }
			bitmap = session_bitmap
			from_session = true
		} else {
			resource := cache.resources[address] or {
				bookmark_favicon_page_resource(app, address) or {
					work.leave()
					if address !in app.background_resource_pending {
						app.enqueue_bookmark_favicon_resource(address, mut jobs)
					}
					return none
				}
			}
			if resource.error != '' || resource.adblock_replacement {
				work.leave()
				app.remember_missing_bookmark_favicon(address)
				return none
			}
			bytes = resource.body.bytes()
		}
	} else {
		bytes = app.background_image_bytes(address) or {
			work.leave()
			app.remember_missing_bookmark_favicon(address)
			return none
		}
	}
	if bitmap == unsafe { nil } {
		bitmap = browser_decode_raster_image_bytes(bytes) or {
			work.leave()
			app.remember_missing_bookmark_favicon(address)
			return none
		}
		if !bookmark_favicon_bitmap_visible(bitmap) {
			work.leave()
			app.remember_missing_bookmark_favicon(address)
			return none
		}
	}
	exported_path := write_bookmark_icon_png(bookmark_icon_cache_path(bytes), bitmap)
	if exported_path == '' {
		work.leave()
		app.remember_missing_bookmark_favicon(address)
		return none
	}
	if !from_session {
		app.publish_session_bookmark_icon(address, exported_path)
	}
	work.leave()
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	image := app.create_image_from_resource_bytes(address, bytes) or {
		cache.image_ids[address.clone()] = -1
		return none
	}
	if !bookmark_favicon_image_drawable(app.ctx, &image) {
		cache.image_ids[address.clone()] = -1
		return none
	}
	cache.image_ids[address.clone()] = image.id
	cache.icon_paths[image.id] = exported_path.clone()
	return app.ctx.get_cached_image_by_idx(image.id)
}

// Encoded bytes of an icon that bookmark_favicon_image already decoded: the
// retained response body for a remote icon and the decoded data URL for a
// bundled one. Exporting never fetches.
fn (app &BrowserApp) bookmark_favicon_bytes(address string) ?[]u8 {
	if address.starts_with('http://') || address.starts_with('https://') {
		cache := app.bookmark_favicon_cache()
		resource := cache.resources[address] or {
			bookmark_favicon_page_resource(app, address) or { return none }
		}
		if resource.error != '' || resource.adblock_replacement { return none }
		return resource.body.bytes()
	}
	return app.background_image_bytes(address) or { return none }
}

fn (app &BrowserApp) cached_browser_bookmark_favicons() []int {
	// Settings snapshots and a changed icon list are temporary. Cache writes
	// below explicitly enter persistent storage before publishing their bytes.
	scratch := platform.begin_thread_scratch('bookmark icon lookup')
	defer { scratch.finish() }
	mut cache := app.browser_text_cache()
	if !app.bookmark_bar_visible() { return cache.bookmark_favicons }
	mut owner := unsafe { &BrowserApp(app) }
	owner.poll_bookmark_favicon_results()
	items := app.bookmarks.items
	mut icons := unsafe { cache.bookmark_favicons }
	mut changed := icons.len != items.len
	if changed { icons = []int{len: items.len, init: -1} }
	mut jobs := []ResourceFetchJob{}
	for index, item in items {
		address := app.cached_browser_bookmark_favicon_url(item.url)
		mut icon := -1
		if address != '' && app.ctx != unsafe { nil } {
			image := if disable_async_bookmark_favicons {
				owner.background_image(address)
			} else {
				owner.bookmark_favicon_image_with_jobs(address, mut jobs)
			}
			if resolved := image { icon = resolved.id }
		}
		if icons[index] == icon { continue }
		if !changed {
			icons = icons.clone()
			changed = true
		}
		icons[index] = icon
	}
	owner.start_bookmark_favicon_batch(jobs)
	if changed {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		cache.bookmark_favicons = icons.clone()
	}
	return cache.bookmark_favicons
}
