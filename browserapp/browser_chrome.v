module main

import os
import processmetrics

import gg
import browsertabs
import browserui
import browsersettings
import platform
import ui

$if macos {
	import browserwindow
}

struct BrowserChromeState {
	width                  int
	height                 int
	address                string
	status                 string
	footer                 string
	javascript_compilation ?int
	back                   bool
	forward                bool
	reload                 bool
	tab_titles             []string
	tab_favicons           []int
	tab_loading            []bool
	hibernation_version    u64
	tab_coloring           bool
	custom_tab_titles      bool
	tab_colors             []browsertabs.TabColor
	selected_tab           int
	debug                  bool
	private                bool
	bookmarks_visible      bool
	bookmarks_version      u64
	bookmarks_error        string
	bookmark_favicons      []int
	bookmark_overflow_open bool
	memory                 string
	ui_version             u64
	devtools               u64
}

fn browser_chrome_requires_update(previous BrowserChromeState, next BrowserChromeState) bool {
	// Layout diagnostics change on every scroll. They have no visible control
	// while the debug strip is hidden, and must not rebuild the toolbar/tabs.
	if !previous.debug && !next.debug {
		return previous != BrowserChromeState{ ...next, status: previous.status }
	}
	return previous != next
}

// VOX_BROWSER_CHROME_DIAGNOSTICS: one line per chrome rebuild naming the
// state fields that changed.
const browser_chrome_diagnostics = os.getenv('VOX_BROWSER_CHROME_DIAGNOSTICS') != ''

fn browser_chrome_changed_fields(previous BrowserChromeState, next BrowserChromeState) string {
	mut fields := []string{}
	if previous.width != next.width || previous.height != next.height { fields << 'size' }
	if previous.address != next.address { fields << 'address' }
	if previous.status != next.status { fields << 'status' }
	if previous.footer != next.footer { fields << 'footer' }
	if (previous.javascript_compilation or { -1 }) != (next.javascript_compilation or { -1 }) {
		fields << 'javascript_compilation'
	}
	if previous.back != next.back || previous.forward != next.forward || previous.reload != next.reload {
		fields << 'navigation'
	}
	if previous.tab_titles != next.tab_titles { fields << 'tab_titles' }
	if previous.tab_favicons != next.tab_favicons { fields << 'tab_favicons' }
	if previous.tab_loading != next.tab_loading { fields << 'tab_loading' }
	if previous.selected_tab != next.selected_tab { fields << 'selected_tab' }
	if previous.private != next.private { fields << 'private' }
	if previous.memory != next.memory { fields << 'memory' }
	if previous.ui_version != next.ui_version { fields << 'ui_version' }
	if previous.devtools != next.devtools { fields << 'devtools' }
	if previous.bookmarks_version != next.bookmarks_version || previous.bookmark_favicons != next.bookmark_favicons {
		fields << 'bookmarks'
	}
	if fields.len == 0 { fields << 'other' }
	return fields.join(',')
}

fn browser_toolbar_height(debug bool) f64 {
	return toolbar_height + if debug { debug_status_height } else { 0.0 }
}

fn browser_debug_modifier(modifier gg.Modifier, is_macos bool) bool {
	if !modifier.has(.shift) || modifier.has(.alt) { return false }
	return if is_macos {
		modifier.has(.super) && !modifier.has(.ctrl)
	} else {
		modifier.has(.ctrl) && !modifier.has(.super)
	}
}

fn is_browser_debug_shortcut(key gg.KeyCode, modifier gg.Modifier) bool {
	if key != .d { return false }
	$if macos {
		return browser_debug_modifier(modifier, true)
	} $else {
		return browser_debug_modifier(modifier, false)
	}
}

fn (mut app BrowserApp) toggle_browser_debug() {
	app.chrome_debug = !app.chrome_debug
	// A cached full-window image has the old strip height and visibility.
	$if macos {
		if app.snapshot_visible { C.native_hide_cached_snapshot() }
	}
	app.snapshot_visible = false
	app.snapshot_hold = false
	app.snapshot_hold_until = 0
	app.snapshot_cached = false
	app.update_browser_chrome(app.browser_chrome.width, app.browser_chrome.height)
	// The next frame resolves the document viewport against the new strip height.
	request_browser_frame()
}

fn (app &BrowserApp) browser_chrome_snapshot_path(resource_url string) string {
	// Keep previous chrome layouts and debug-only diagnostics out of normal
	// startup snapshots, while retaining the shared snapshots cache directory.
	settings := browsersettings.current()
	return cached_snapshot_path('${resource_url}\nui2-classic-chrome-v6:locale=${browserui.ui_locale()}:build=${browserui.build_timestamp}:custom-titles=${settings.enable_custom_tab_titles}:tab-coloring=${settings.enable_tab_coloring}:private=${app.private}:${app.chrome_debug}:${app.browser_tab_snapshot_key()}:zoom=${app.page_zoom}:bookmarks=${app.bookmark_bar_visible()}:${if app.bookmarks != unsafe { nil } {
		app.bookmarks.version
	} else {
		u64(0)
	}}')
}

fn (app &BrowserApp) chrome_footer() string {
	if app.hovered_link != '' { return app.hovered_link }
	if app.js_messages.len > 0 {
		// Console stacks must stay on the single-line status surface.
		return app.cached_browser_console_footer()
	}
	return app.source_label
}

fn (app &BrowserApp) browser_chrome_state(width int, height int) BrowserChromeState {
	settings := browsersettings.current()
	titles := app.cached_browser_tab_titles(settings.enable_custom_tab_titles)
	tab_coloring := settings.enable_tab_coloring
	return BrowserChromeState{
		memory:                 app.browser_ui().memory_label
		ui_version:             app.browser_ui().version
		devtools:               app.devtools_state_version()
		tab_titles:             titles
		tab_favicons:           app.cached_browser_tab_favicons()
		tab_loading:            app.browser_tab_loading_states()
		hibernation_version:    if app.process_tabs() { app.tabs.session.revision } else if app.tabs != unsafe { nil } { app.tabs.hibernation_version } else { u64(0) }
		tab_coloring:           tab_coloring
		custom_tab_titles:      settings.enable_custom_tab_titles
		tab_colors:             if tab_coloring { app.browser_tab_colors() } else { []browsertabs.TabColor{} }
		selected_tab:           app.browser_selected_tab()
		width:                  width
		height:                 height
		address:                app.address
		status:                 app.status
		footer:                 app.chrome_footer()
		javascript_compilation: if app.js_runtime != unsafe { nil } {
			app.js_runtime.javascript_compilation_progress()
		} else {
			?int(none)
		}
		back:                   app.can_traverse_history(-1)
		forward:                app.can_traverse_history(1)
		reload:                 app.history_index >= 0
		debug:                  app.chrome_debug
		private:                app.private
		bookmarks_visible:      app.bookmark_bar_visible()
		bookmarks_version:      if app.bookmarks != unsafe { nil } {
			app.bookmarks.version
		} else {
			u64(0)
		}
		bookmarks_error:        app.bookmarks_error
		bookmark_overflow_open: app.bookmark_overflow_open
		bookmark_favicons:      app.cached_browser_bookmark_favicons()
	}
}

fn chrome_navigation_button(id string, title string, x f64, enabled bool) ui.Element {
	if id in ['back', 'forward', 'reload'] {
		action := match id { 'back' { browserui.NavigationAction.back } 'forward' { browserui.NavigationAction.forward } else { browserui.NavigationAction.reload } }
		return browserui.navigation_button(action, ui.rect(x, tab_strip_height + 4, 22, 22), enabled)
	}
	return ui.Element{
		...ui.button(id, title, ui.rect(x, tab_strip_height + 4, 22, 22),
			ui.BoxStyle{ transparent: true }, ui.TextStyle{ size: 17, color: 0x7d7d7d })
		enabled:             enabled
		tooltip:             title
		accessibility_label: title
	}
}

// System-font labels measure glyphs the face lacks through CoreText's complete
// fallback cascade, which is built on first use. Keep the toolbar's symbols on
// faces that contain them: the history clock names Menlo, the face that cascade
// selects, and browserui draws the native information mark (see its comment).
fn chrome_history_text_style() ui.TextStyle {
	$if macos {
		return ui.TextStyle{ size: 17, color: 0x7d7d7d, font_family: 'Menlo' }
	} $else {
		return ui.TextStyle{ size: 17, color: 0x7d7d7d }
	}
}

// The address field's toolbar geometry, shared with its suggestion dropdown.
const address_field_left = 98.0
const address_field_top = 5.0
const address_field_height = 20.0

fn browser_address_field_width(window_width int, private bool) f64 {
	width := f64(window_width)
	// The private indicator sits between the address field and the history
	// button, so a private window gives it 26px of the address field.
	reserve := 138 + if private { 26 } else { 0 }
	return if width > reserve + 24 { width - reserve } else { 24.0 }
}

fn browser_chrome_elements(chrome BrowserChromeState, tab_strip ui.Element, bookmarks []ui.Element) []ui.Element {
	width := f64(chrome.width)
	address_width := browser_address_field_width(chrome.width, chrome.private)
	memory := if chrome.memory != '' { chrome.memory } else { ui.text('memory') }
	// The toolbar owns its children from construction, including the tab strip
	// and optional bookmark bar. UI2 Element records are large to copy.
	mut children := []ui.Element{cap: 9}
	children << browserui.address_info_mark('address-info', ui.rect(78, tab_strip_height + 6, 18, 20), 0x888888)
	children << ui.Element{ ...chrome_navigation_button('back', '‹', 5, chrome.back), tooltip: browserui.tr('nav.back'), accessibility_label: browserui.tr('nav.back') }
	children << ui.Element{ ...chrome_navigation_button('forward', '›', 27, chrome.forward), tooltip: browserui.tr('nav.forward'), accessibility_label: browserui.tr('nav.forward') }
	children << ui.Element{ ...chrome_navigation_button('reload', '↻', 49, chrome.reload), tooltip: browserui.tr('nav.reload'), accessibility_label: browserui.tr('nav.reload') }
	children << browserui.address_field(ui.rect(address_field_left, tab_strip_height + address_field_top,
		address_width, address_field_height), chrome.address)
	if chrome.private {
		children << browserui.private_indicator(ui.rect(width - 58, tab_strip_height + 6, 18, 18))
	}
	children << ui.Element{
		...chrome_navigation_button('history', '◷', width - 32, true)
		text_style:          chrome_history_text_style()
		tooltip:             browserui.tr('menu.history')
		accessibility_label: browserui.tr('menu.history')
	}
	children << ui.Element{
		...ui.label('load-status', chrome.status, ui.rect(12, tab_strip_height + toolbar_height, width - 24, debug_status_height), ui.TextStyle{ color: 0x555555, size: 12 })
		hidden: !chrome.debug
	}
	children << tab_strip
	if bookmarks.len > 0 { children << bookmarks[0] }
	height := tab_strip_height + browser_toolbar_height(chrome.debug) + if chrome.bookmarks_visible {
		bookmark_bar_height
	} else {
		0.0
	}
	return [
		ui.view('toolbar', ui.rect(0, 0, width, height), ui.BoxStyle{ bg: 0xf7f7f7 }, children),
		browserui.status_bar(ui.rect(0, f64(chrome.height) - status_bar_height, width,
			status_bar_height), chrome.footer, memory, javascript_compilation: chrome.javascript_compilation),
	]
}

$if vox_ui2 ? {
	fn (mut app BrowserApp) mount_ui2_chrome(parent voidptr, width int, height int) !voidptr {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { address_bar_owner }
		owner.app = app
		$if macos { browserwindow.prepare_chrome_window(parent) }
		chrome := app.browser_chrome_state(width, height)
		ui.mount_embedded_browser(parent, app.browser_chrome_ui_elements(chrome), address_bar_event)!
		app.browser_chrome = chrome
		app.native_address_bar = true
		ui.install_embedded_keys(browser_ui_key)
		ui.install_embedded_wheel(browser_ui_scroll)
		install_browser_menus()
		app.start_browser_memory_chrome()
		app.sync_browser_tab_loading_animation(chrome)
		return ui.embedded_browser_control('address')
	}
}

fn (mut app BrowserApp) update_browser_chrome(width int, height int) {
	load_instruction_stage := processmetrics.begin_instruction_stage('browser_chrome')
	defer { load_instruction_stage.finish() }
	$if vox_ui2 ? {
		if !app.native_address_bar { return }
		chrome := app.browser_chrome_state(width, height)
		changed := browser_chrome_requires_update(app.browser_chrome, chrome)
		if changed && browser_chrome_diagnostics {
			eprintln('VOX_BROWSER_CHROME update changed=${browser_chrome_changed_fields(app.browser_chrome, chrome)}')
		}
		app.browser_chrome = chrome
		app.sync_browser_tab_loading_animation(chrome)
		if !changed { return }
		// UI2 retains action IDs and menu keys after the frame scratch expires.
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		ui.update_embedded_browser(app.browser_chrome_ui_elements(chrome))
	}
}

fn (mut app BrowserApp) activate_browser_chrome(action string) {
	if action.starts_with('address-suggestion:') {
		app.activate_address_suggestion(action)
		return
	}
	if action.starts_with('tab-rename:') {
		app.show_browser_tab_title_editor(action.all_after(':'))
		return
	}
	if action.starts_with('find-bar:') {
		app.browser_find_bar_action(action)
		return
	}
	if action.starts_with('tab-title-editor:') {
		app.browser_tab_title_editor_action(action)
		return
	}
	if action.starts_with('tab-color-menu:') {
		app.show_tab_color_menu(action.all_after(':'))
		return
	}
	if action.starts_with('browser-menu:') {
		app.browser_popup_action(action)
		return
	}
	if action.starts_with('devtools:') {
		app.devtools_action(action)
		return
	}
	if action.starts_with('bookmark-') || action.starts_with('bookmarks-') {
		app.activate_browser_bookmarks(action)
		return
	}
	if action.starts_with('tab-') {
		app.activate_tab_chrome(action)
		return
	}
	match action {
		'history' { app.open_browser_history() }
		'private-window' { app.open_private_window() }
		'devtools-toggle' { app.toggle_devtools() }
		'devtools-inspect' { app.start_devtools_picker() }
		'devtools-console' { app.show_devtools_console() }
		'back' {
			app.blur_address_bar()
			app.history_go(-1)
		}
		'forward' {
			app.blur_address_bar()
			app.history_go(1)
		}
		'reload' {
			app.blur_address_bar()
			app.reload()
		}
		'home' {
			app.blur_address_bar()
			app.navigate('about:home', true)
		}
		'address-submit' { app.submit_address_bar() }
		else { return }
	}
	request_browser_frame()
}

fn install_browser_menus() {
	$if vox_ui2 ? {
		ui.install_embedded_menus('Vox', [ui.Menu{
			title: browserui.tr('menu.browser')
			items: [
				ui.menu_item_with_shortcut('private-window', browserui.tr('menu.private-window'), 'cmd+shift+n'),
				ui.menu_item_with_shortcut('settings-open', browserui.tr('menu.settings'), 'cmd+,'),
				ui.menu_item('extensions-open', browserui.tr('menu.extensions')),
				ui.menu_item_with_shortcut('history', browserui.tr('menu.history'), 'cmd+y'),
				ui.menu_item_with_shortcut('devtools-toggle', browserui.tr('menu.devtools'), 'cmd+alt+i'),
				ui.menu_item_with_shortcut('devtools-inspect', browserui.tr('menu.inspect'), 'cmd+shift+c'),
				ui.menu_item_with_shortcut('devtools-console', browserui.tr('menu.console'), 'cmd+alt+j'),
			]
		}])
	}
}
