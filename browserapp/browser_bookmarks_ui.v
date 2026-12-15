module main

import bookmarkui
import browserui
import crypto.sha256
import os
import platform
import stbi
import ui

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
		dark:     chrome.dark_theme
		error:    chrome.bookmarks_error
		items:    items
	}
}

// UI2's image API takes paths on every backend. Publish a content-addressed PNG
// once, using the browser's existing decoder (including ICO), without another
// request or a platform-specific image control.
fn (app &BrowserApp) browser_bookmark_icon_path(address string, image_id int) string {
	if image_id < 0 { return '' }
	scratch := platform.begin_thread_scratch('bookmark icon export')
	defer { scratch.finish() }
	bytes := app.bookmark_favicon_bytes(app.cached_browser_bookmark_favicon_url(address)) or { return '' }
	return app.browser_ui_icon_path(image_id, bytes)
}

fn (app &BrowserApp) browser_ui_icon_path(image_id int, bytes []u8) string {
	mut cache := app.browser_text_cache()
	if path := cache.bookmark_icon_paths[image_id] { return path }
	path := browser_cache_entry_path(browser_cache_root(), 'bookmark-icons', sha256.hexhash(bytes.bytestr())) + '.png'
	if !os.is_file(path) {
		bitmap := browser_decode_raster_image_bytes(bytes) or { return '' }
		os.mkdir_all(os.dir(path)) or { return '' }
		stbi.stbi_write_png(path, bitmap.width, bitmap.height, 4, bitmap.data.data, bitmap.width * 4) or { return '' }
	}
	persistent := platform.enter_persistent()
	cache.bookmark_icon_paths[image_id] = path.clone()
	platform.leave_persistent(persistent)
	return cache.bookmark_icon_paths[image_id]
}

fn (app &BrowserApp) browser_chrome_ui_elements(chrome BrowserChromeState) []ui.Element {
	// Every chrome surface below reads the palette from this global, so it is
	// set before the tab strip is built.
	browserui.set_chrome_dark(chrome.dark_theme)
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
