module main

import bookmarkui
import crypto.sha256
import dom
import os
import platform
import stbi
import time
import ui

const bookmark_icon_png_signature = [u8(0x89), `P`, `N`, `G`, `\r`, `\n`, 0x1a, `\n`]

fn (app &BrowserApp) browser_bookmark_ui_state(chrome BrowserChromeState) bookmarkui.State {
	if !chrome.bookmarks_visible { return bookmarkui.State{} }
	mut items := []bookmarkui.Item{}
	for index, item in app.bookmarks.items {
		icon := if index < chrome.bookmark_favicons.len {
			chrome.bookmark_favicons[index]
		} else {
			-1
		}
		items << bookmarkui.Item{ title: item.title, url: item.url, icon: app.browser_bookmark_icon_path(item.url, icon) }
	}
	return bookmarkui.State{
		width:    chrome.width
		height:   chrome.height
		top:      app.bookmark_bar_top()
		visible:  chrome.bookmarks_visible
		overflow: chrome.bookmark_overflow_open
		error:    chrome.bookmarks_error
		items:    items
	}
}

fn bookmark_icon_cache_path(bytes []u8) string {
	return browser_cache_entry_path(browser_cache_root(), 'bookmark-icons', sha256.hexhash(bytes.bytestr())) + '.png'
}

fn bookmark_icon_file_valid(path string) bool {
	if path == '' || !os.is_file(path) { return false }
	if os.file_size(path) < bookmark_icon_png_signature.len { return false }
	scratch := platform.begin_thread_scratch('bookmark icon validation')
	defer { scratch.finish() }
	bytes := os.read_bytes(path) or { return false }
	if bytes.len < bookmark_icon_png_signature.len
		|| bytes[..bookmark_icon_png_signature.len] != bookmark_icon_png_signature {
		return false
	}
	bitmap := browser_decode_raster_image_bytes(bytes) or { return false }
	return bookmark_favicon_bitmap_visible(bitmap)
}

fn write_bookmark_icon_png(path string, bitmap &dom.Bitmap_) string {
	if path == '' || !bookmark_favicon_bitmap_visible(bitmap) { return '' }
	if bookmark_icon_file_valid(path) { return path }
	os.mkdir_all(os.dir(path)) or { return '' }
	temporary_path := '${path}.${os.getpid()}.${time.sys_mono_now()}.tmp'
	stbi.stbi_write_png(temporary_path, bitmap.width, bitmap.height, 4, bitmap.data.data, bitmap.pitch) or {
		os.rm(temporary_path) or {}
		return ''
	}
	if !bookmark_icon_file_valid(temporary_path) {
		os.rm(temporary_path) or {}
		return ''
	}
	platform.atomic_replace_file(temporary_path, path) or {
		os.rm(temporary_path) or {}
		if bookmark_icon_file_valid(path) { return path }
		return ''
	}
	return path
}

// UI2's image API takes paths on every backend. Publish a content-addressed PNG
// once, using the browser's existing decoder (including ICO), without another
// request or a platform-specific image control.
fn (app &BrowserApp) browser_bookmark_icon_path(address string, image_id int) string {
	if image_id < 0 { return '' }
	cache := app.bookmark_favicon_cache()
	if path := cache.icon_paths[image_id] { return path }
	scratch := platform.begin_thread_scratch('bookmark icon export')
	defer { scratch.finish() }
	bytes := app.bookmark_favicon_bytes(app.cached_browser_bookmark_favicon_url(address)) or { return '' }
	return app.browser_ui_icon_path(image_id, bytes)
}

fn (app &BrowserApp) browser_ui_icon_path(image_id int, bytes []u8) string {
	if image_id < 0 { return '' }
	mut cache := app.bookmark_favicon_cache()
	if path := cache.icon_paths[image_id] { return path }
	mut path := bookmark_icon_cache_path(bytes)
	if !bookmark_icon_file_valid(path) {
		bitmap := browser_decode_raster_image_bytes(bytes) or { return '' }
		path = write_bookmark_icon_png(path, bitmap)
		if path == '' { return '' }
	}
	persistent := platform.enter_persistent()
	cache.icon_paths[image_id] = path.clone()
	platform.leave_persistent(persistent)
	return cache.icon_paths[image_id]
}

fn (app &BrowserApp) browser_chrome_ui_elements(chrome BrowserChromeState) []ui.Element {
	tab_strip := app.browser_tab_strip(chrome)
	bookmarks := bookmarkui.elements(app.browser_bookmark_ui_state(chrome))
	mut elements := browser_chrome_elements(chrome, tab_strip, bookmarks)
	if page := app.youtube {
		elements << app.youtube_elements(page, chrome.width, f64(app.page_top()), f64(chrome.height - app.status_height()))
	}
	// The bar belongs to the toolbar. Overflow floats over the document.
	if bookmarks.len > 1 { elements << bookmarks[1..] }
	elements << app.devtools_elements(chrome.width, chrome.height)
	elements << app.browser_settings_overlay(chrome.width, chrome.height)
	elements << app.address_suggestion_elements(chrome)
	elements << app.browser_popup_elements(chrome.width, chrome.height)
	elements << app.browser_update_overlay(chrome.width, chrome.height)
	return elements
}
