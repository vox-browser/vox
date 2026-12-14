module main

import adblock
import browsertabs
import browsersettings
import browserui
import encoding.base64
import os
import platform
import sokol.sapp
import time
import ui

$if macos {
	import browserwindow
} $else $if linux {
	#include "@VMODROOT/native/include/native_browser_tab_process_linux.h"
	fn C.vox_tab_x11_available(voidptr, uint) i32
	fn C.vox_tab_x11_frame(voidptr, uint, &f64)
	fn C.vox_tab_x11_show(voidptr, uint, i32, f64, f64, f64, f64)
	fn C.vox_tab_x11_focus(voidptr, uint) i32
}

// A process started by Session.open joins its group as a hidden tab.
fn joins_process_tab_group() bool {
	return os.getenv('VOX_TAB_GROUP') != ''
}

fn (app &BrowserApp) process_tabs() bool {
	return app.tabs != unsafe { nil } && app.tabs.session != unsafe { nil }
}

fn (mut app BrowserApp) request_browser_reopen() {
	if app.process_tabs() {
		app.tabs.session.request_reopen() or { eprintln('Vox: cannot reopen window: ${err}') }
	} else {
		$if vox_ui2 ? { ui.embedded_host_action('show') }
	}
	request_browser_frame()
}

fn (app &BrowserApp) browser_tab_count() int {
	if app.process_tabs() { return app.tabs.session.state.tabs.len }
	return if app.tabs != unsafe { nil } { app.tabs.pages.len } else { 1 }
}

// The tab strip highlights this process's own tab. Its window is on screen
// only while that tab is the shown one, so a switch never shows another
// selection: the previous window keeps its highlight until the newly selected
// tab's window covers it, and a hidden window is already current when shown.
fn (app &BrowserApp) browser_selected_tab() int {
	if app.process_tabs() {
		own := app.tabs.session.index()
		return if own >= 0 { own } else { app.tabs.session.selected_index() }
	}
	return if app.tabs != unsafe { nil } { app.tabs.selected } else { 0 }
}

fn process_tab_window_frame() browsertabs.Frame {
	mut values := [4]f64{}
	$if macos {
		snapshot := browserwindow.snapshot(sapp.macos_get_window())
		return browser_window_owner.state.tab_frame(browser_window_frame(snapshot.frame), snapshot.fullscreen)
	} $else $if linux {
		C.vox_tab_x11_frame(sapp.x11_get_display(), uint(sapp.x11_get_window()), &values[0])
	}
	return browsertabs.Frame{ x: values[0], y: values[1], width: values[2], height: values[3] }
}

fn (mut app BrowserApp) update_process_tab_window(visible bool, frame browsertabs.Frame) bool {
	$if macos {
		window := sapp.macos_get_window()
		fullscreen := browserwindow.snapshot(window).fullscreen
		mut owner := unsafe { browser_window_owner }
		owner.background_tab = !visible
		action := app.tabs.window_handoff.next(visible, frame.fullscreen, fullscreen,
			owner.state.transitioning, i64(time.sys_mono_now()))
		if action == .wait { return false }
		if action == .shown { return true }
		if action != .exit_fullscreen {
			// Never set the frame of a window already occupying a native Space.
			geometry := if fullscreen { browserwindow.Frame{} } else {
				browserwindow.Frame{ x: frame.x, y: frame.y, width: frame.width, height: frame.height }
			}
			browserwindow.show_tab_window(window, visible, geometry)
		}
		if action in [.enter_fullscreen, .exit_fullscreen] {
			$if vox_ui2 ? { ui.embedded_host_action('fullscreen') }
			return false
		}
	} $else $if linux {
		display := sapp.x11_get_display()
		window := uint(sapp.x11_get_window())
		retry_at := app.tabs.process_focus_retry_at
		if !visible || retry_at == 0 {
			C.vox_tab_x11_show(display, window, i32(visible), frame.x, frame.y, frame.width,
				frame.height)
		}
		if visible {
			now := time.sys_mono_now()
			if now < retry_at { return false }
			if C.vox_tab_x11_focus(display, window) == 0 {
				// Keep the previous tab up until the window manager completes the map.
				app.tabs.process_focus_retry_at = now + 25 * time.millisecond
				return false
			}
		}
		app.tabs.process_focus_retry_at = 0
	}
	return true
}

fn (mut app BrowserApp) start_process_tabs() {
	// Windows uses the shared in-process tabs until its window grouping host
	// supports hiding, activating and detaching independently owned windows.
	$if windows { return }
	if app.process_tabs() || app.ctx == unsafe { nil } || !sapp.isvalid() || app.screenshot_path != '' {
		return
	}
	$if linux {
		// Sokol is valid on Wayland too, but only X11 can manage a window
		// per process. Keep the shared in-process tabs without X11 handles.
		if C.vox_tab_x11_available(sapp.x11_get_display(), uint(sapp.x11_get_window())) == 0 {
			return
		}
	}
	app.initialize_browser_tabs()
	if app.tabs.closing_process { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	folder := os.getenv('VOX_TAB_GROUP')
	app.tabs.session = if folder == '' {
		browsertabs.create(process_tab_window_frame()) or {
			eprintln('Vox: ${err}')
			app.quit_process_tab()
			return
		}
	} else {
		browsertabs.join(folder, os.getenv('VOX_TAB_ID')) or {
			eprintln('Vox: ${err}')
			app.quit_process_tab()
			return
		}
	}
	if folder == '' && app.browser_ui().tab_color != .none {
		app.tabs.session.set_color(app.tabs.session.id, app.browser_ui().tab_color) or { eprintln(err) }
	}
	if folder == '' && app.browser_ui().custom_tab_title != '' {
		app.tabs.session.set_custom_title(app.tabs.session.id, app.browser_ui().custom_tab_title) or { eprintln(err) }
	}
	app.tabs.process_visible = folder == ''
	app.tabs.spare_enabled = spare_process_tabs_enabled()
	app.watch_process_tabs()
	if folder != '' {
		app.tabs.process_initializing = true
		$if macos {
			browserwindow.prepare_tab_window(sapp.macos_get_window())
		}
	}
	mut timer := platform.Timer.create_repeating(100, fn [mut app] () { app.poll_process_tabs() })
	app.tabs.process_timer = timer
	timer.start()
}

// Poll as soon as any tab saves the session, so a switch is shown at once.
fn (mut app BrowserApp) watch_process_tabs() {
	app.tabs.session.watch(process_tabs_changed, app)
}

fn process_tabs_changed(context voidptr) {
	mut app := unsafe { &BrowserApp(context) }
	if app.process_tabs() && !app.tabs.closing_process {
		app.tabs.session.invalidate_poll()
		app.poll_process_tabs()
	}
}

// A deselected or closed tab keeps its window on screen until the newly
// selected tab has ordered its own window over it. Hiding first leaves the
// screen without a browser window until the next tab notices the switch,
// which reads as the whole browser blinking. A tab that does not appear in
// time (for example because it hung) stops holding the old window up.
fn (mut app BrowserApp) holds_replaced_tab_window() bool {
	session := app.tabs.session
	if !app.tabs.process_visible || app.tabs.process_initializing || session.visible()
		|| session.replaced() || !session.state.tabs.any(it.id == session.state.selected) {
		app.tabs.hold_window_until = 0
		return false
	}
	now := time.sys_mono_now()
	if app.tabs.hold_window_until == 0 {
		// Give a replacement entering its own Space time to acknowledge it.
		wait := if session.state.frame.fullscreen { browserui.fullscreen_handoff_timeout } else { i64(0) }
		app.tabs.hold_window_until = now + 1_000_000_000 + wait
	}
	return now < app.tabs.hold_window_until
}

// Sokol carries out a quit in its next frame. A closed tab quits from a timer
// or session wake, after the tab replacing it covered its window, and a
// covered macOS window draws no frames: close that window directly.
fn (mut app BrowserApp) quit_process_tab() {
	app.tabs.closing_process = true
	sapp.quit()
	$if macos {
		browserwindow.close_tab_window(sapp.macos_get_window())
	} $else {
		request_browser_frame()
	}
}

fn browser_tab_executable() !string {
	$if macos {
		if path := browserwindow.launch_executable_path() {
			if os.is_file(path) && os.is_executable(path) { return path }
		}
	}
	// A manually moved bundle can still have a valid path to the running image.
	return adblock.current_executable_path()
}

fn (app &BrowserApp) process_tab_arguments(address string) []string {
	mut call_arguments := ['--window-width=${app.viewport_width}',
		'--window-height=${app.viewport_height + app.chrome_height()}', '--js-engine=${app.js_engine}']
	if app.warm_libjs { call_arguments << '--warm-libjs' }
	if app.script_policy == .enabled { call_arguments << '--enable-javascript' }
	if app.script_policy == .disabled { call_arguments << '--disable-javascript' }
	if app.auto_open_devtools { call_arguments << '--auto-open-devtools-for-tabs' }
	call_arguments << address
	return call_arguments
}

fn (mut app BrowserApp) open_process_tab(address string, background bool) {
	opener_id := if address !in ['', 'about:blank', browser_new_tab_url] { app.tabs.session.id } else { '' }
	app.open_process_tab_after(address, background, opener_id)
}

fn (mut app BrowserApp) open_process_tab_after(address string, background bool, opener_id string) {
	call_arguments := app.process_tab_arguments(address)
	executable := browser_tab_executable() or {
		eprintln('Vox: cannot locate the new-tab executable: ${err}')
		return
	}
	app.tabs.session.open_after(executable, call_arguments, background, process_tab_window_frame(), opener_id) or {
		eprintln('Vox: ${err}')
		return
	}
	request_browser_frame()
}

fn (mut app BrowserApp) activate_process_tab(action string) {
	mut session := app.tabs.session
	count := session.state.tabs.len
	if count == 0 { return }
	selected := session.selected_index()
	frame := process_tab_window_frame()
	match action {
		'tab-new' { app.open_process_new_tab() }
		'tab-next' { session.select((selected + 1) % count, frame) or { eprintln(err) } }
		'tab-previous' {
			session.select((selected + count - 1) % count, frame) or { eprintln(err) }
		}
		'tab-last' { session.select(count - 1, frame) or { eprintln(err) } }
		'tab-close' { app.close_process_tab(selected) }
		else {
			if action.starts_with('tab-open:') || action.starts_with('tab-open-background:') {
				app.open_process_tab(action.all_after(':'), action.starts_with('tab-open-background:'))
			} else if action.starts_with('tab-select:') {
				session.select(action.all_after(':').int(), frame) or { eprintln(err) }
			} else if action.starts_with('tab-close:') {
				app.close_process_tab(action.all_after(':').int())
			} else if action.starts_with('tab-move:') {
				indices := action.all_after(':').split(':')
				if indices.len == 2 {
					session.move(indices[0].int(), indices[1].int()) or { eprintln(err) }
				}
			} else if action.starts_with('tab-detach:') {
				session.detach(action.all_after(':').int()) or { eprintln(err) }
			}
		}
	}
	app.poll_process_tabs()
	request_browser_frame()
}

fn (mut app BrowserApp) close_process_tab(index int) {
	if index < 0 || index >= app.tabs.session.state.tabs.len { return }
	if app.tabs.session.state.tabs.len == 1 {
		// Keep the last document alive until its replacement has started.
		app.open_process_new_tab()
		if app.tabs.session.state.tabs.len > 1 { app.tabs.close_after_replacement = true }
		return
	}
	app.tabs.session.close(index, process_tab_window_frame()) or { eprintln(err) }
}

// A new tab shows the group's spare at once when one has started. Starting a
// process and presenting its first window frame otherwise takes ~400 ms.
fn (mut app BrowserApp) open_process_new_tab() {
	mut session := app.tabs.session
	adopted := session.adopt_spare(process_tab_window_frame()) or {
		eprintln('Vox: ${err}')
		false
	}
	if adopted {
		// The replacement spare starts once the new tab has been shown.
		app.tabs.spare_wanted_since = 0
		request_browser_frame()
		return
	}
	app.open_process_tab(browser_new_tab_url, false)
}

// `VOX_SPARE_TAB=0` disables spare new-tab processes and `1` forces them on.
// Test windows default to off: an unrequested process starting during a
// measurement would add its startup work to the host.
fn spare_process_tabs_enabled() bool {
	setting := os.getenv('VOX_SPARE_TAB')
	if setting != '' { return setting != '0' }
	return os.getenv('VOX_TEST_WINDOW') == ''
}

const spare_tab_settle_ns = i64(500_000_000)
const spare_tab_loading_limit_ns = i64(5_000_000_000)
const spare_tab_retry_ns = i64(10_000_000_000)

// The shown tab keeps one spare started for the next new tab. It waits until
// its own page has been presented and finished loading (or a bounded period
// has passed), so the spare does not compete with the page the user sees.
fn (mut app BrowserApp) maintain_spare_process_tab() {
	session := app.tabs.session
	if !app.tabs.spare_enabled || !app.tabs.process_visible || !session.visible()
		|| session.has_spare() || !app.initial_window_frame_presented {
		app.tabs.spare_wanted_since = 0
		return
	}
	now := time.sys_mono_now()
	if app.tabs.spare_wanted_since == 0 { app.tabs.spare_wanted_since = now }
	waited := now - app.tabs.spare_wanted_since
	if now < app.tabs.spare_retry_at || waited < spare_tab_settle_ns
		|| (app.browser_document_loading() && waited < spare_tab_loading_limit_ns) {
		return
	}
	// A spare that exits early is replaced after a delay, never in a loop.
	app.tabs.spare_retry_at = now + spare_tab_retry_ns
	app.tabs.spare_wanted_since = 0
	executable := browser_tab_executable() or { return }
	app.tabs.session.open_spare(executable, app.process_tab_arguments(browser_new_tab_url)) or {
		eprintln('Vox: cannot start a spare tab: ${err}')
	}
}

fn browser_tab_executable_stamp() string {
	path := browser_tab_executable() or { return '' }
	info := os.stat(path) or { return '' }
	return '${info.inode}:${info.size}:${info.mtime}'
}

// A rebuilt bundle replaces the executable while the spare waits. Exit so a
// new tab runs the installed build, as a freshly started tab process would.
fn (mut app BrowserApp) spare_process_tab_outdated() bool {
	now := time.sys_mono_now()
	if now < app.tabs.spare_checked_at { return false }
	app.tabs.spare_checked_at = now + 1_000_000_000
	stamp := browser_tab_executable_stamp()
	if app.tabs.spare_executable == '' {
		// poll_process_tabs runs in the persistent scope.
		app.tabs.spare_executable = stamp.clone()
		return false
	}
	return stamp != app.tabs.spare_executable
}

fn process_tab_icon_data_url(bytes []u8) string {
	// Current V can stringify an encoder call inside interpolation as an Option.
	return 'data:image/png;base64,' + base64.encode(bytes)
}

fn (mut app BrowserApp) poll_process_tabs() {
	if !app.process_tabs() || app.tabs.polling_process || app.browser_tabs_busy() || platform.arena_entered() {
		return
	}
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	app.tabs.polling_process = true
	defer { app.tabs.polling_process = false }
	// Publish encoded icon bytes, so other processes never refetch a page's icon.
	// A sleeping tab has no document to query. Keep its published icon.
	icon := if app.sleeping != none { app.tabs.process_icon_id } else { app.browser_tab_favicon_id() }
	if icon != app.tabs.process_icon_id {
		app.tabs.process_icon_id = icon
		app.tabs.process_icon = ''
		if icon >= 0 {
			cache := app.browser_text_cache()
			address := if cache.favicon_fallback {
				browser_tab_fallback_favicon_url(app.document)
			} else {
				cache.favicon_url
			}
			if bytes := app.background_image_bytes(address) {
				app.tabs.process_icon = process_tab_icon_data_url(bytes)
			}
		}
	}
	mut session := app.tabs.session
	previous := session.revision
	session.poll_loading_if_due(app.browser_tab_title(), app.address, app.tabs.process_icon,
		app.initial_window_frame_presented, app.browser_document_loading()) or {
		eprintln('Vox: tab session failed: ${err}')
		sapp.quit()
		return
	}
	index := session.index()
	spare := index < 0 && session.is_spare()
	if spare && (session.state.tabs.len == 0 || app.spare_process_tab_outdated()) {
		app.quit_process_tab()
		return
	}
	if index < 0 && !spare {
		if app.holds_replaced_tab_window() { return }
		app.quit_process_tab()
		return
	}
	if index >= 0 {
		if session.visible() || session.state.tabs[index].detach || !session.is_hibernated(index) {
			app.wake_document()
		} else if !app.tabs.process_visible && app.sleeping == none {
			if !app.discard_background_document() { session.wake(index) or { eprintln(err) } }
		}
	}
	if index >= 0 && session.state.tabs[index].detach {
		mut frame := process_tab_window_frame()
		frame.fullscreen = false
		frame.x += 40
		frame.y -= 40
		app.tabs.session = session.detach_self(frame) or {
			eprintln(err)
			return
		}
		session = app.tabs.session
		app.tabs.process_initializing = true
		app.watch_process_tabs()
	}
	if app.tabs.close_after_replacement && !session.visible() && !app.holds_replaced_tab_window() {
		app.tabs.close_after_replacement = false
		session.leave() or { eprintln(err) }
		app.quit_process_tab()
		return
	}
	visible := session.visible() || app.holds_replaced_tab_window()
	transition := visible != app.tabs.process_visible || app.tabs.process_focus_retry_at != 0
		|| app.tabs.window_handoff.pending()
		|| (app.tabs.process_initializing && app.initial_window_frame_presented)
	if transition && visible && !app.tabs.window_handoff.pending() {
		// A hidden window still shows the chrome of its last frame, for
		// example an adopted spare's strip without its own tab. Bring it up
		// to date before the window is ordered in, not in a frame after.
		app.sync_address_bar()
		app.update_window_title()
		app.update_browser_chrome(app.browser_chrome.width, app.browser_chrome.height)
	}
	if transition && app.update_process_tab_window(visible, session.state.frame) {
		app.tabs.process_initializing = false
		app.tabs.process_visible = visible
		app.hidden_since = if visible { i64(0) } else { i64(time.sys_mono_now()) }
		if !visible { app.blur_address_bar() }
		if visible {
			session.mark_shown() or { eprintln('Vox: ${err}') }
		}
		if app.document != unsafe { nil } {
			app.document.update_the_visibility_state(if visible { .visible } else { .hidden })
			app.document.set_embedder_window_active(visible)
		}
		if visible && (app.address == '' || app.address == browser_new_tab_url) {
			app.focus_address_bar()
		}
	}
	if !visible && app.sleeping == none {
		app.poll_background_browser_tab()
		if app.tabs.auto_hibernate && index >= 0 && app.hidden_since > 0
			&& i64(time.sys_mono_now()) - app.hidden_since >= tab_hibernation_timeout_ns {
			app.hidden_since = i64(time.sys_mono_now())
			session.hibernate(index) or { eprintln(err) }
		}
	}
	app.maintain_spare_process_tab()
	if session.take_reopen_request() {
		$if vox_ui2 ? { ui.embedded_host_action('show') }
	}
	if time.sys_mono_now() >= app.tabs.profile_refresh_at {
		app.tabs.profile_refresh_at = time.sys_mono_now() + 1_000_000_000
		settings := browsersettings.current()
		if browser_settings_ui.languages != settings.languages {
			apply_preferred_languages()
			if app.native_address_bar { install_browser_menus() }
			mut state := app.browser_ui()
			state.version++
			app.refresh_browser_ui()
		}
		app.refresh_browser_appearance(settings.force_dark_enabled)
		if app.browser_chrome.tab_coloring != settings.enable_tab_coloring
			|| app.browser_chrome.custom_tab_titles != settings.enable_custom_tab_titles {
			if !settings.enable_custom_tab_titles && app.browser_ui().tab_title_editor != none {
				app.dismiss_browser_popup()
			}
			app.invalidate_tab_customization_snapshot()
			app.refresh_browser_ui()
		}
		// Profile writers merge under a process lock; refresh readers without
		// overwriting another tab's history, bookmarks or per-domain zoom.
		if app.browsing_history != unsafe { nil } {
			version := app.browsing_history.version
			app.browsing_history.reload() or {}
			if version != app.browsing_history.version { request_browser_frame() }
		}
		if app.bookmarks != unsafe { nil } {
			version := app.bookmarks.version
			app.bookmarks.reload() or {}
			if version != app.bookmarks.version {
				$if macos {
					if app.snapshot_visible { C.native_hide_cached_snapshot() }
				}
				app.snapshot_visible = false
				app.snapshot_hold = false
				app.snapshot_hold_until = 0
				app.snapshot_cached = false
				app.update_browser_chrome(app.browser_chrome.width, app.browser_chrome.height)
				request_browser_frame()
			}
		}
		if app.zoom_levels != unsafe { nil } {
			app.zoom_levels.reload() or {}
			if app.document != unsafe { nil } {
				app.set_browser_zoom(app.zoom_levels.for_url(app.document.url_string()))
			}
		}
	}
	if previous != session.revision { request_browser_frame() }
}
