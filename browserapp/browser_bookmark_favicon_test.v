module main

import bookmarkui
import browserbookmarks
import browsersettings
import browsertabs
import crypto.sha256
import dom
import encoding.base64
import gg
import os
import page
import platform
import time

$if vox_ui2 ? {
	import ui
}

const bookmark_favicon_png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII='
const bookmark_favicon_transparent_png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUAAXpeqz8AAAAASUVORK5CYII='

fn test_bookmark_favicon_url_cache_owns_keys_and_values_after_caller_retires() {
	mut app := &BrowserApp{}
	mut caller := platform.new_arena('bookmark URL caller')
	host := 'custom${os.getpid()}.example'
	expected := 'https://${host}:8443/favicon.ico'
	entry := caller.enter()
	mut entered := true
	defer {
		if entered { caller.leave(entry) }
		caller.release()
	}
	address := 'https://${host}:8443/path?q=old#fragment'
	$if prealloc { assert caller.contains(address.str) }
	resolved := app.cached_browser_bookmark_favicon_url(address)
	assert resolved == expected
	assert !caller.contains(resolved.str)
	// Map iteration clones string keys into the caller. Verify the retained
	// key through a lookup after this caller has actually retired instead.
	caller.leave(entry)
	entered = false
	caller.reset()
	assert resolved == expected
	assert app.cached_browser_bookmark_favicon_url('https://${host}:8443/path?q=old#fragment') == resolved
	assert app.cached_browser_bookmark_favicon_url('https://other.example/new') == 'https://other.example/favicon.ico'
}

fn test_warm_bookmark_icon_lookups_do_not_retain_per_frame_url_records() {
	directory := os.join_path(os.temp_dir(), 'vox-bookmark-cache-${os.getpid()}-${time.sys_mono_now()}')
	browsersettings.initialize(os.join_path(directory, 'settings.json'))!
	defer { os.rmdir_all(directory) or {} }
	mut app := bookmark_favicon_app()
	defer { app.document.finalize() }
	app.bookmarks.seed_optimized_sites()!
	before_icons := app.cached_browser_bookmark_favicons()
	assert before_icons.len == app.bookmarks.items.len && before_icons.any(it >= 0)
	addresses := ['https://custom.example/path?q=1', 'file:///private/icon.png',
		'https://user:secret@custom.example/', 'javascript:void(0)']
	for address in addresses { _ = app.cached_browser_bookmark_favicon_url(address) }
	before := platform.thread_arena_usage().used
	for _ in 0 .. 1024 {
		assert app.cached_browser_bookmark_favicons() == before_icons
		for address in addresses { _ = app.cached_browser_bookmark_favicon_url(address) }
	}
	cached_bytes := platform.thread_arena_usage().used - before
	$if prealloc { assert cached_bytes < 1024 }
	for address in addresses[1..] { assert app.cached_browser_bookmark_favicon_url(address) == '' }
	control_before := platform.thread_arena_usage().used
	for _ in 0 .. 1024 {
		for address in addresses {
			assert browser_bookmark_favicon_url(address) == app.cached_browser_bookmark_favicon_url(address)
		}
	}
	control_bytes := platform.thread_arena_usage().used - control_before
	eprintln('BOOKMARK_FAVICON_URL_CACHE cached_bytes=${cached_bytes} control_bytes=${control_bytes}')
}

fn bookmark_favicon_app() &BrowserApp {
	return &BrowserApp{
		document: dom.Document.create(dom.URL{value: 'vox://newtab'})
		ctx: gg.new_context(native_rendering: true, width: 800, height: 600)
		bookmarks: browserbookmarks.open('') or { panic(err) }
		background_resource_results: chan PreloadedResource{cap: 4}
	}
}

fn test_bookmark_icons_decode_offline_and_keep_published_chrome_state_immutable() {
	mut app := bookmark_favicon_app()
	defer { app.document.finalize() }
	app.bookmarks.seed_optimized_sites()!
	before := app.browser_chrome_state(800, 600)
	assert before.bookmark_favicons.len == 4
	assert before.bookmark_favicons.all(it >= 0)
	assert app.background_resource_pending.len == 0
	assert app.browser_chrome_state(800, 600).bookmark_favicons == before.bookmark_favicons
	app.bookmarks.remove(0)!
	after := app.browser_chrome_state(800, 600)
	assert after.bookmark_favicons.len == 3
	assert before.bookmark_favicons.len == 4
	assert after.bookmark_favicons == before.bookmark_favicons[1..]
}

fn test_bookmark_favicon_completion_refreshes_chrome_without_waiting_or_mutating_prior_state() {
	mut app := bookmark_favicon_app()
	defer { app.document.finalize() }
	app.bookmarks.add('https://custom.example/path', 'Custom')!
	app.bookmarks.toggle_visible()!
	address := 'https://custom.example/favicon.ico'
	app.background_resource_pending[address] = true
	before := app.browser_chrome_state(800, 600)
	assert before.bookmark_favicons == [-1]
	app.resource_cache[address] = PreloadedResource{url: address, body: base64.decode(bookmark_favicon_png).bytestr()}
	after := app.browser_chrome_state(800, 600)
	assert after.bookmark_favicons[0] >= 0
	assert browser_chrome_requires_update(before, after)
	assert before.bookmark_favicons == [-1]
	assert browser_bookmark_favicon_url('https://custom.example/path?q=x') == address
	for url in ['file:///private/icon.png', 'https://user:secret@custom.example/', 'javascript:void(0)'] {
		assert browser_bookmark_favicon_url(url) == ''
	}
}

// A completed background fetch that followed a redirect leaves final_url
// different from the requested url. Drawing the bookmark bar must decode that
// retained body directly, never re-enter a blocking network fetch per frame.
fn test_redirected_remote_favicon_decodes_without_resynchronous_fetch() {
	mut app := bookmark_favicon_app()
	defer { app.document.finalize() }
	app.bookmarks.add('https://redirect.example/path', 'Redirect')!
	app.bookmarks.toggle_visible()!
	address := 'https://redirect.example/favicon.ico'
	app.resource_cache[address] = PreloadedResource{
		url:       address
		final_url: 'https://cdn.redirect.example/favicon.ico'
		body:      base64.decode(bookmark_favicon_png).bytestr()
	}
	first := app.browser_chrome_state(800, 600)
	assert first.bookmark_favicons.len == 1
	assert first.bookmark_favicons[0] >= 0
	// Decoded once and reused; no new background request and no refetch.
	assert address !in app.background_resource_pending
	second := app.browser_chrome_state(800, 600)
	assert second.bookmark_favicons == first.bookmark_favicons
}

// Exporting a decoded icon for the UI reads the retained bytes directly. A
// redirected response must not be revalidated with a blocking request: the
// export runs inside a temporary scratch, and a request issued there leaves
// its HTTP/2 timeout watchdog polling retired memory.
fn test_bookmark_icon_export_uses_retained_bytes_without_refetch() {
	mut app := bookmark_favicon_app()
	defer { app.document.finalize() }
	app.bookmarks.add('https://redirect.example/path', 'Redirect')!
	app.bookmarks.toggle_visible()!
	address := 'https://redirect.example/favicon.ico'
	body := base64.decode(bookmark_favicon_png).bytestr()
	app.resource_cache[address] = PreloadedResource{
		url:       address
		final_url: 'https://cdn.redirect.example/favicon.ico'
		body:      body
	}
	bytes := app.bookmark_favicon_bytes(address) or { panic('retained icon bytes missing') }
	assert bytes.bytestr() == body
	assert address !in app.background_resource_pending
	state := app.browser_chrome_state(800, 600)
	assert state.bookmark_favicons.len == 1 && state.bookmark_favicons[0] >= 0
	path := app.browser_bookmark_icon_path('https://redirect.example/path', state.bookmark_favicons[0])
	assert path.ends_with('.png') && os.is_file(path)
	bitmap := browser_decode_raster_image_bytes(os.read_bytes(path)!)!
	assert bitmap.width == 1 && bitmap.height == 1
	assert address !in app.background_resource_pending
	missing := app.bookmark_favicon_bytes('https://missing.example/favicon.ico') or { []u8{} }
	assert missing.len == 0
	bundled := app.bookmark_favicon_bytes('data:image/png;base64,${bookmark_favicon_png}') or { panic('bundled icon bytes missing') }
	assert bundled.bytestr() == body
}

// An errored favicon response is remembered as absent so the chrome neither
// re-requests it nor retries a synchronous fetch on later frames.
fn test_errored_remote_favicon_is_remembered_absent_without_refetch() {
	mut app := bookmark_favicon_app()
	defer { app.document.finalize() }
	app.bookmarks.add('https://missing.example/path', 'Missing')!
	app.bookmarks.toggle_visible()!
	address := 'https://missing.example/favicon.ico'
	app.resource_cache[address] = PreloadedResource{url: address, error: 'HTTP 404'}
	first := app.browser_chrome_state(800, 600)
	assert first.bookmark_favicons == [-1]
	assert address !in app.background_resource_pending
	second := app.browser_chrome_state(800, 600)
	assert second.bookmark_favicons == [-1]
	assert address !in app.background_resource_pending
}

fn test_bookmark_favicons_are_shared_across_tabs_and_survive_navigation() {
	owner := page.Page.create(1.0)!
	mut app := &BrowserApp{
		page_model:                  owner
		ctx:                         gg.new_context(native_rendering: true, width: 800, height: 600)
		bookmarks:                   browserbookmarks.open('')!
		navigation_results:          chan NavigationResult{cap: 4}
		background_resource_results: chan PreloadedResource{cap: max_cached_resources}
	}
	app.install_chrome_widget_input_bridge()
	app.initialize_browser_tabs()
	defer {
		for mut tab in app.tabs.pages { tab.dispose_browser_tab() }
		app.application.close()
	}
	app.bookmarks.add('https://lobste.rs/', 'Lobsters')!
	app.bookmarks.add('https://en.wikipedia.org/wiki/Main_Page', 'Wikipedia')!
	app.bookmarks.toggle_visible()!
	app.install_loaded_page(LoadedPage{
		url:          browser_new_tab_url
		content_type: 'text/html'
		status:       'New Tab'
	}, true)
	icon_url := 'https://lobste.rs/favicon.ico'
	body := base64.decode(bookmark_favicon_png).bytestr()
	// Deliver the remote favicon through the shared window channel and poll it.
	mut cache := app.bookmark_favicon_cache()
	cache.pending[icon_url] = true
	cache.results <- PreloadedResource{ url: icon_url, body: body }
	app.poll_background_resources()
	assert icon_url !in cache.pending
	new_tab_chrome := app.browser_chrome_state(800, 600)
	assert new_tab_chrome.bookmark_favicons.len == 2
	assert new_tab_chrome.bookmark_favicons.all(it >= 0)
	new_tab_ui := app.browser_bookmark_ui_state(new_tab_chrome)
	assert new_tab_ui.items[0].icon != '' && os.is_file(new_tab_ui.items[0].icon)
	assert new_tab_ui.items[1].icon != '' && os.is_file(new_tab_ui.items[1].icon)

	// Navigating this tab replaces its DocumentSession (and empties resource_cache).
	// Previously decoded bookmark favicons must stay intact rather than reverting to circles.
	app.install_loaded_page(LoadedPage{
		url:          'https://lobste.rs/'
		markup:       '<!doctype html><title>Lobsters</title>'
		content_type: 'text/html'
	}, true)
	assert app.resource_cache.len == 0
	navigated_chrome := app.browser_chrome_state(800, 600)
	assert navigated_chrome.bookmark_favicons == new_tab_chrome.bookmark_favicons
	navigated_ui := app.browser_bookmark_ui_state(navigated_chrome)
	assert navigated_ui.items[0].icon == new_tab_ui.items[0].icon
	assert navigated_ui.items[1].icon == new_tab_ui.items[1].icon

	// A second tab opened on another site must reuse the exact same icons without refetching.
	app.activate_tab_chrome('tab-new')
	mut second_tab := app.active_browser_tab()
	second_tab.install_loaded_page(LoadedPage{
		url:          'https://en.wikipedia.org/wiki/Main_Page'
		markup:       '<!doctype html><title>Wikipedia</title>'
		content_type: 'text/html'
	}, true)
	assert second_tab.resource_cache.len == 0
	second_chrome := second_tab.browser_chrome_state(800, 600)
	assert second_chrome.bookmark_favicons == new_tab_chrome.bookmark_favicons
	second_ui := second_tab.browser_bookmark_ui_state(second_chrome)
	assert second_ui.items[0].icon == new_tab_ui.items[0].icon
	assert second_ui.items[1].icon == new_tab_ui.items[1].icon
	assert icon_url !in second_tab.background_resource_pending
	assert icon_url !in cache.pending

	// Closing the original tab must leave cached icons usable in the remaining tab.
	app.close_browser_tab(0)
	after_close_chrome := second_tab.browser_chrome_state(800, 600)
	assert after_close_chrome.bookmark_favicons == new_tab_chrome.bookmark_favicons
	after_close_ui := second_tab.browser_bookmark_ui_state(after_close_chrome)
	assert after_close_ui.items[0].icon == new_tab_ui.items[0].icon
}

fn test_transparent_and_corrupt_bookmark_favicons_fall_back_to_placeholder() {
	mut app := bookmark_favicon_app()
	defer {
		app.document.finalize()
		app.application.close()
	}
	app.bookmarks.add('https://techcrunch.com/', 'TechCrunch')!
	app.bookmarks.add('https://broken.example/', 'Broken')!
	app.bookmarks.add('https://valid.example/', 'Valid')!
	app.bookmarks.toggle_visible()!
	app.resource_cache['https://techcrunch.com/favicon.ico'] = PreloadedResource{
		url:  'https://techcrunch.com/favicon.ico'
		body: base64.decode(bookmark_favicon_transparent_png).bytestr()
	}
	app.resource_cache['https://broken.example/favicon.ico'] = PreloadedResource{
		url:  'https://broken.example/favicon.ico'
		body: '<html>not an icon</html>'
	}
	app.resource_cache['https://valid.example/favicon.ico'] = PreloadedResource{
		url:  'https://valid.example/favicon.ico'
		body: base64.decode(bookmark_favicon_png).bytestr()
	}
	chrome := app.browser_chrome_state(800, 600)
	assert chrome.bookmark_favicons[0] == -1
	assert chrome.bookmark_favicons[1] == -1
	assert chrome.bookmark_favicons[2] >= 0
	ui_state := app.browser_bookmark_ui_state(chrome)
	assert ui_state.items[0].icon == ''
	assert ui_state.items[1].icon == ''
	assert ui_state.items[2].icon != '' && os.is_file(ui_state.items[2].icon)
	bar := bookmarkui.elements(ui_state)[0]
	assert bar.children[0].text == '○ TechCrunch' && bar.children[0].image_path == ''
	assert bar.children[1].text == '○ Broken' && bar.children[1].image_path == ''
	assert bar.children[2].text == 'Valid' && bar.children[2].image_path == ui_state.items[2].icon
}

fn test_corrupt_cached_icon_file_is_replaced_and_export_failure_uses_placeholder() {
	previous_cache_dir := os.getenv('LADYBIRD_CACHE_DIR')
	temp_root := os.join_path(os.temp_dir(), 'vox-bookmark-icon-export-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(temp_root)!
	os.setenv('LADYBIRD_CACHE_DIR', temp_root, true)
	defer {
		if previous_cache_dir != '' {
			os.setenv('LADYBIRD_CACHE_DIR', previous_cache_dir, true)
		} else {
			os.unsetenv('LADYBIRD_CACHE_DIR')
		}
		os.rmdir_all(temp_root) or {}
	}
	body := base64.decode(bookmark_favicon_png).bytestr()
	expected_path := browser_cache_entry_path(temp_root, 'bookmark-icons', sha256.hexhash(body)) + '.png'
	os.mkdir_all(os.dir(expected_path))!
	// Plant an empty corrupt file at the target cache path.
	os.write_file(expected_path, '')!
	mut app := bookmark_favicon_app()
	defer {
		app.document.finalize()
		app.application.close()
	}
	app.bookmarks.add('https://repaired.example/', 'Repaired')!
	app.bookmarks.toggle_visible()!
	app.resource_cache['https://repaired.example/favicon.ico'] = PreloadedResource{
		url:  'https://repaired.example/favicon.ico'
		body: body
	}
	chrome := app.browser_chrome_state(800, 600)
	assert chrome.bookmark_favicons.len == 1 && chrome.bookmark_favicons[0] >= 0
	repaired_path := app.browser_bookmark_icon_path('https://repaired.example/', chrome.bookmark_favicons[0])
	assert repaired_path == expected_path
	assert bookmark_icon_file_valid(repaired_path)

	// Point cache dir at a regular file so export fails; bookmark must fall back to placeholder.
	blocker := os.join_path(temp_root, 'cache-blocker')
	os.write_file(blocker, 'not a directory')!
	os.setenv('LADYBIRD_CACHE_DIR', blocker, true)
	mut blocked_app := bookmark_favicon_app()
	defer {
		blocked_app.document.finalize()
		blocked_app.application.close()
	}
	blocked_app.bookmarks.add('https://unwritable.example/', 'Unwritable')!
	blocked_app.bookmarks.toggle_visible()!
	blocked_app.resource_cache['https://unwritable.example/favicon.ico'] = PreloadedResource{
		url:  'https://unwritable.example/favicon.ico'
		body: body
	}
	blocked_chrome := blocked_app.browser_chrome_state(800, 600)
	assert blocked_chrome.bookmark_favicons == [-1]
	blocked_ui := blocked_app.browser_bookmark_ui_state(blocked_chrome)
	assert blocked_ui.items[0].icon == ''
	assert bookmarkui.elements(blocked_ui)[0].children[0].text == '○ Unwritable'

	// Restore writable cache dir and verify truncated PNG (>8 bytes with valid
	// magic header) is repaired, while a pre-existing all-transparent PNG is rejected.
	os.setenv('LADYBIRD_CACHE_DIR', temp_root, true)
	os.write_file(expected_path, '\x89PNG\r\n\x1a\ncorrupt-truncated-body')!
	assert !bookmark_icon_file_valid(expected_path)
	mut truncated_app := bookmark_favicon_app()
	defer {
		truncated_app.document.finalize()
		truncated_app.application.close()
	}
	truncated_app.bookmarks.add('https://truncated.example/', 'Truncated')!
	truncated_app.bookmarks.toggle_visible()!
	truncated_app.resource_cache['https://truncated.example/favicon.ico'] = PreloadedResource{
		url:  'https://truncated.example/favicon.ico'
		body: body
	}
	truncated_chrome := truncated_app.browser_chrome_state(800, 600)
	assert truncated_chrome.bookmark_favicons.len == 1 && truncated_chrome.bookmark_favicons[0] >= 0
	assert bookmark_icon_file_valid(expected_path)

	transparent_bytes := base64.decode(bookmark_favicon_transparent_png)
	transparent_path := bookmark_icon_cache_path(transparent_bytes)
	os.mkdir_all(os.dir(transparent_path))!
	os.write_file_array(transparent_path, transparent_bytes)!
	assert !bookmark_icon_file_valid(transparent_path)
	assert truncated_app.browser_ui_icon_path(999, transparent_bytes) == ''
}

fn test_process_tabs_share_bookmark_favicons_via_session_folder() {
	session_dir := os.join_path(os.temp_dir(), 'vox-bookmark-session-${os.getpid()}-${time.sys_mono_now()}')
	os.mkdir_all(session_dir)!
	defer { os.rmdir_all(session_dir) or {} }
	body := base64.decode(bookmark_favicon_png).bytestr()

	mut first := bookmark_favicon_app()
	first.tabs = &BrowserTabs{ session: &browsertabs.Session{ folder: session_dir, id: 'tab-1' } }
	defer {
		first.document.finalize()
		first.application.close()
	}
	first.bookmarks.add('https://lobste.rs/', 'Lobsters')!
	first.bookmarks.toggle_visible()!
	first.resource_cache['https://lobste.rs/favicon.ico'] = PreloadedResource{
		url:  'https://lobste.rs/favicon.ico'
		body: body
	}
	first_chrome := first.browser_chrome_state(800, 600)
	assert first_chrome.bookmark_favicons.len == 1 && first_chrome.bookmark_favicons[0] >= 0
	published := first.process_tab_bookmark_icon_path('https://lobste.rs/favicon.ico')
	assert bookmark_icon_file_valid(published)

	// Separate process-tab BrowserApp with its own App, BookmarkFaviconCache,
	// gg.Context, and empty resource_cache reuses Tab 1's published icon.
	mut second := bookmark_favicon_app()
	second.tabs = &BrowserTabs{ session: &browsertabs.Session{ folder: session_dir, id: 'tab-2' } }
	defer {
		second.document.finalize()
		second.application.close()
	}
	second.bookmarks.add('https://lobste.rs/', 'Lobsters')!
	second.bookmarks.toggle_visible()!
	assert second.resource_cache.len == 0
	second_chrome := second.browser_chrome_state(800, 600)
	assert second_chrome.bookmark_favicons.len == 1 && second_chrome.bookmark_favicons[0] >= 0
	assert 'https://lobste.rs/favicon.ico' !in second.bookmark_favicon_cache().pending
	assert 'https://lobste.rs/favicon.ico' !in second.background_resource_pending
	second_ui := second.browser_bookmark_ui_state(second_chrome)
	assert second_ui.items[0].icon != '' && bookmark_icon_file_valid(second_ui.items[0].icon)

	// Icons decoded before a session attaches are published once the session starts.
	mut early := bookmark_favicon_app()
	defer {
		early.document.finalize()
		early.application.close()
	}
	early.bookmarks.add('https://early.example/', 'Early')!
	early.bookmarks.toggle_visible()!
	early.resource_cache['https://early.example/favicon.ico'] = PreloadedResource{
		url:  'https://early.example/favicon.ico'
		body: body
	}
	assert early.browser_chrome_state(800, 600).bookmark_favicons[0] >= 0
	early.tabs = &BrowserTabs{ session: &browsertabs.Session{ folder: session_dir, id: 'tab-3' } }
	early.publish_session_bookmark_favicons()
	assert bookmark_icon_file_valid(early.process_tab_bookmark_icon_path('https://early.example/favicon.ico'))
}

fn test_third_party_page_errors_do_not_poison_window_bookmark_favicon_cache() {
	mut app := bookmark_favicon_app()
	defer {
		app.document.finalize()
		app.application.close()
	}
	app.bookmarks.add('https://blocked-by-page.example/', 'Blocked')!
	app.bookmarks.add('https://errored-by-page.example/', 'Errored')!
	app.bookmarks.toggle_visible()!
	blocked_url := 'https://blocked-by-page.example/favicon.ico'
	errored_url := 'https://errored-by-page.example/favicon.ico'
	// Prevent live network requests in the test while verifying cache poisoning.
	app.background_resource_pending[blocked_url] = true
	app.background_resource_pending[errored_url] = true
	app.resource_cache[blocked_url] = PreloadedResource{
		url:                 blocked_url
		source_url:          'https://en.wikipedia.org/wiki/Main_Page'
		adblock_replacement: true
	}
	app.resource_cache[errored_url] = PreloadedResource{
		url:        errored_url
		source_url: 'https://lobste.rs/'
		error:      'HTTP 403'
	}
	before := app.browser_chrome_state(800, 600)
	assert before.bookmark_favicons == [-1, -1]
	cache := app.bookmark_favicon_cache()
	assert blocked_url !in cache.image_ids
	assert errored_url !in cache.image_ids

	// Once first-party bookmark fetches complete, both bookmarks decode cleanly.
	body := base64.decode(bookmark_favicon_png).bytestr()
	mut shared := app.bookmark_favicon_cache()
	shared.resources[blocked_url] = PreloadedResource{ url: blocked_url, body: body }
	shared.resources[errored_url] = PreloadedResource{ url: errored_url, body: body }
	after := app.browser_chrome_state(800, 600)
	assert after.bookmark_favicons.len == 2 && after.bookmark_favicons.all(it >= 0)
}

fn test_bookmark_favicon_fetches_batch_and_deduplicate_jobs() {
	mut app := bookmark_favicon_app()
	defer {
		app.document.finalize()
		app.application.close()
	}
	mut jobs := []ResourceFetchJob{}
	assert app.bookmark_favicon_image_with_jobs('https://alpha.example/favicon.ico', mut jobs) == none
	assert app.bookmark_favicon_image_with_jobs('https://alpha.example/favicon.ico', mut jobs) == none
	assert app.bookmark_favicon_image_with_jobs('https://beta.example/favicon.ico', mut jobs) == none
	assert jobs.len == 2
	assert jobs[0].url == 'https://alpha.example/favicon.ico'
	assert jobs[1].url == 'https://beta.example/favicon.ico'
	assert 'https://alpha.example/favicon.ico' in app.bookmark_favicon_cache().pending
	assert 'https://beta.example/favicon.ico' in app.bookmark_favicon_cache().pending
}

$if vox_ui2 ? {
	#include "@VMODROOT/native/include/native_browser_bookmarks_test_darwin.h"
	fn C.native_test_address_window() voidptr
	fn C.native_test_address_parent(window voidptr) voidptr
	fn C.native_test_address_close(window voidptr)
	fn C.native_test_bookmark_has_favicon(control voidptr) int
	fn C.native_test_bookmark_capture(control voidptr, path &char)
	fn C.native_test_chrome_click(control voidptr)

	fn test_native_default_favicons_and_overflow_render_and_click_the_programming_bookmark() {
		window := C.native_test_address_window()
		mut app := bookmark_favicon_app()
		app.bookmarks.seed_optimized_sites()!
		app.mount_ui2_chrome(C.native_test_address_parent(window), 800, 600)!
		defer { app.unmount_address_bar(); app.document.finalize(); C.native_test_address_close(window) }
		for index in 0 .. 4 { assert C.native_test_bookmark_has_favicon(ui.embedded_browser_control('bookmark-open:${index}')) != 0 }
		if path := os.getenv_opt('VOX_BOOKMARK_CAPTURE') { C.native_test_bookmark_capture(ui.embedded_browser_control('bookmarks-bar'), path.str) }
		app.navigation_work_depth = 1
		C.native_test_chrome_click(ui.embedded_browser_control('bookmark-open:1'))
		assert (app.deferred_navigation_input or { panic('missing bookmark click') }).address == 'https://old.reddit.com/r/programming/'
		app.update_browser_chrome(140, 600)
		C.native_test_chrome_click(ui.embedded_browser_control('bookmarks-more'))
		for index in 0 .. 4 { assert C.native_test_bookmark_has_favicon(ui.embedded_browser_control('bookmark-open:${index}')) != 0 }
	}

	fn test_native_remote_icon_completion_preserves_the_existing_button() {
		window := C.native_test_address_window()
		mut app := bookmark_favicon_app()
		app.bookmarks.add('https://custom.example/path', 'Custom')!
		app.bookmarks.toggle_visible()!
		address := 'https://custom.example/favicon.ico'
		app.background_resource_pending[address] = true
		app.mount_ui2_chrome(C.native_test_address_parent(window), 800, 600)!
		defer { app.unmount_address_bar(); app.document.finalize(); C.native_test_address_close(window) }
		button := ui.embedded_browser_control('bookmark-open:0')
		assert button != unsafe { nil } && C.native_test_bookmark_has_favicon(ui.embedded_browser_control('bookmark-open:0')) == 0
		app.resource_cache[address] = PreloadedResource{url: address, body: base64.decode(bookmark_favicon_png).bytestr()}
		app.update_browser_chrome(800, 600)
		assert C.native_test_bookmark_has_favicon(ui.embedded_browser_control('bookmark-open:0')) != 0
		assert ui.embedded_browser_control('bookmark-open:0') == button
	}
}
