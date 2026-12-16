module main

import browserui
import browsertabs
import devtools
import dom
import platform
import ui
import gg
import sokol.sapp
import math
import time

@[heap]
struct BrowserUIState {
mut:
	window_clicks   browserui.WindowClicks
	swipe           browserui.Swipe
	memory_label    string
	memory_timer    &platform.Timer = unsafe { nil }
	tab_loading_timer &platform.Timer = unsafe { nil }
	tab_loading_frame int
	tab_loading []bool
	version         u64
	navigation_images map[string]int
	popup           ?browserui.Popup
	link            string
	select_node     &dom.Node = unsafe { nil }
	select_document dom.UniqueNodeID
	select_popup_timer &platform.Timer = unsafe { nil }
	tab_color       browsertabs.TabColor
	tab_color_target string
	custom_tab_title string
	tab_title_target string
	tab_title_editor ?browserui.TabTitleEditor
	tab_title_focus_pending bool
	password_prompt   ?browserui.PasswordPrompt
	password_fill_target ?&dom.Element
	password_fill_document dom.UniqueNodeID
	find_bar        ?browserui.FindBar
	find_focus_pending bool
	address_dropdown ?browserui.AddressDropdown
	// The next address edit came from a deletion, cut, paste or undo.
	address_inline_blocked bool
	devtools_panel  &devtools.DevTools = unsafe { nil }
	// UI2 control to focus once the panel has rendered.
	devtools_focus  string
	// The page element a context menu's Inspect row reveals.
	inspect_node    &dom.Node = unsafe { nil }
	inspect_document voidptr
	inspect_generation int
}

fn (app &BrowserApp) browser_ui() &BrowserUIState {
	if app.browser_ui_ != unsafe { nil } { return app.browser_ui_ }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut owner := unsafe { &BrowserApp(app) }
	owner.browser_ui_ = &BrowserUIState{}
	return owner.browser_ui_
}

fn (mut app BrowserApp) refresh_browser_ui() {
	app.update_browser_chrome(app.browser_chrome.width, app.browser_chrome.height)
	request_browser_frame()
}

fn (app &BrowserApp) browser_popup_elements(width int, height int) []ui.Element {
	state := app.browser_ui()
	// The save prompt outlives the navigation it was opened for, so it is a
	// panel rather than a transient menu and takes precedence over one.
	if prompt := state.password_prompt { return prompt.elements(f64(width), f64(app.page_top())) }
	if editor := state.tab_title_editor { return editor.elements(f64(width), f64(height)) }
	if popup := state.popup {
		if state.select_popup_timer != unsafe { nil } { return []ui.Element{} }
		return popup.elements(f64(width), f64(height))
	}
	if bar := state.find_bar { return bar.elements(f64(width), f64(app.page_top())) }
	return []ui.Element{}
}

fn (mut app BrowserApp) dismiss_browser_popup() {
	if app.browser_ui_ == unsafe { nil } { return }
	mut state := app.browser_ui()
	if editor := state.tab_title_editor {
		if ui.focused_id() == editor.input_id() { ui.blur_embedded_textbox() }
	}
	if state.select_node != unsafe { nil } && app.document != unsafe { nil }
		&& state.select_document == app.document.unique_id() {
		app.close_browser_select_picker(state.select_node)
	}
	$if macos && vox_ui2 ? && !ui_custom_rendering ? {
		if state.select_popup_timer != unsafe { nil } {
			state.select_popup_timer.stop()
			state.select_popup_timer = unsafe { nil }
			if popup := state.popup { browserui.cancel_native_popup(popup.token) }
		}
	}
	state.select_node = unsafe { nil }
	state.inspect_node = unsafe { nil }
	state.link = ''
	state.tab_color_target = ''
	state.tab_title_target = ''
	state.tab_title_editor = none
	state.tab_title_focus_pending = false
	// The password prompt is not a popup: it must survive the navigation that
	// follows a submitted login form.
	state.password_fill_target = none
	state.popup = none
	state.version++
}

fn (mut app BrowserApp) browser_popup_action(action string) {
	mut state := app.browser_ui()
	popup := state.popup or { return }
	parts := action.split(':')
	if parts.len != 3 || parts[1].u64() != popup.token { return }
	id := parts[2]
	if id != 'dismiss' && !popup.rows.any(it.id == id && it.enabled && !it.group && !it.separator) {
		return
	}
	link := state.link
	inspect_node := state.inspect_node
	inspect_document := state.inspect_document
	inspect_generation := state.inspect_generation
	if id.starts_with('tab-color-') {
		app.complete_tab_color_menu(id.all_after('tab-color-'))
		app.dismiss_browser_popup()
		app.refresh_browser_ui()
		return
	}
	if id.starts_with('select-') {
		app.complete_browser_select_picker(id.all_after('select-').u32())
		app.dismiss_browser_popup()
		app.refresh_browser_ui()
		return
	}
	app.dismiss_browser_popup()
	app.refresh_browser_ui()
	if id == 'inspect' { app.inspect_remembered_devtools_target(inspect_node, inspect_document, inspect_generation) }
	if id == 'link-open' { app.activate_tab_chrome('tab-open-background:${link}') }
	if id == 'link-copy' {
		$if vox_ui2 ? {
			ui.copy_embedded_text(link)
		}
		$if linux || ui_custom_rendering ? {
			ui.copy_embedded_text(link)
		}
	}
}

fn (mut app BrowserApp) handle_browser_popup_key(key string) bool {
	mut state := app.browser_ui()
	mut popup := state.popup or { return false }
	if state.select_popup_timer != unsafe { nil } && key != 'escape' { return false }
	if key !in ['up', 'down', 'home', 'end', 'enter', 'space', 'escape', 'tab'] { return false }
	action := if key == 'tab' { 'browser-menu:${popup.token}:dismiss' } else { popup.key(key) }
	state.popup = popup
	state.version++
	if action != '' {
		app.browser_popup_action(action)
	} else {
		app.refresh_browser_ui()
		ui.scroll_to_rect('browser-menu-list', 0, f64(popup.active) * 28, popup.width, 28)
	}
	return true
}

fn browser_ui_event(event string) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if address_bar_owner.app == unsafe { nil } { return }
	mut app := address_bar_owner.app.active_browser_tab()
	if event.starts_with('youtube-') {
		app.youtube_action(event)
		return
	}
	if event.starts_with('update-') || event == 'panel-close:update' {
		browser_update_event(event)
		return
	}
	if event.starts_with('settings-') || event.starts_with('extensions-') || event == 'panel-close:settings' {
		browser_settings_event(event)
		return
	}
	if event == 'host-reopen' {
		app.request_browser_reopen()
		return
	}
	if event.starts_with('pointer:') {
		parts := event.split(':')
		if parts.len != 5 { return }
		if parts[2].starts_with('tabdrag-') {
			if parts[1] == 'middle' {
				app.activate_tab_chrome('tab-close:${parts[2].all_after('tabdrag-')}')
				return
			}
			typ := match parts[1] {
				'down' { sapp.EventType.mouse_down }
				'drag' { sapp.EventType.mouse_move }
				else { sapp.EventType.mouse_up }
			}
			app.handle_browser_tab_drag_target(&gg.Event{ typ: typ, mouse_button: .left, mouse_x: f32(parts[3].f64()), mouse_y: f32(parts[4].f64()) }, app.browser_chrome.width, parts[2].all_after('tabdrag-').int())
			mut ui_state := app.browser_ui()
			ui_state.version++
			app.refresh_browser_ui()
		}
		if parts[2] == 'devtools-resize' && parts[1] in ['down', 'drag'] {
			app.resize_devtools(parts[4].f64())
			return
		}
		$if vox_ui2 ?|| linux {
			if parts[2] == 'window-drag' && parts[1] == 'down' {
				mut state := app.browser_ui()
				double_click := state.window_clicks.press(time.sys_mono_now(), parts[3].f64(), parts[4].f64())
				ui.embedded_host_action(if double_click { 'zoom' } else { 'drag' })
			}
		}
		return
	}
	if event.starts_with('tabdrag-') {
		app.activate_tab_chrome('tab-select:${event.all_after('tabdrag-')}')
		return
	}
	if event.starts_with('window-') {
		$if vox_ui2 ? || linux || (windows && ui_custom_rendering ?) {
			ui.embedded_host_action(event.all_after('window-'))
		}
		return
	}
	if event == 'address-change' {
		app.update_address_suggestions(ui.text('address'))
		return
	}
	app.activate_browser_chrome(event)
}

fn browser_ui_key(event ui.KeyEvent) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if address_bar_owner.app == unsafe { nil } { return }
	mut app := address_bar_owner.app.active_browser_tab()
	mut update_keys := browser_update_ui.notice.open
	$if vox_ui2 ? {
		update_keys = update_keys && ui.embedded_key_panel() == 'update'
	}
	if update_keys {
		action := browser_update_ui.notice.key_action(event.code.name(), event.cmd || event.ctrl)
		if action != '' {
			browser_update_event(action)
			ui.consume_key()
		}
		// Keep focus traversal and focused-button activation with UI2.
		$if !vox_ui2 ? {
			if event.code !in [.tab, .space] { ui.consume_key() }
		}
		return
	}
	mut settings_keys := browser_settings_visible()
	$if vox_ui2 ? {
		settings_keys = settings_keys && ui.embedded_key_panel() == 'settings'
	}
	if settings_keys {
		if event.code == .escape || (event.code == .w && (event.cmd || event.ctrl)) {
			close_browser_settings()
			ui.consume_key()
		} else if event.code == .tab && event.ctrl {
			if next := ui.tab_bar_key(browser_settings_sidebar(browser_settings_ui.section), event) {
				browser_settings_event(ui.tab_bar_tab_action(browser_settings_sidebar_id, next.state.selected))
				ui.consume_key()
			}
		}
		return
	}
	if app.browser_ui().tab_title_editor != none {
		if event.code == .escape || (event.code == .w && (event.cmd || event.ctrl)) {
			app.dismiss_browser_popup()
			app.refresh_browser_ui()
			ui.consume_key()
		} else if event.code == .enter {
			editor := app.browser_ui().tab_title_editor or { return }
			app.browser_tab_title_editor_action(editor.action('save'))
			ui.consume_key()
		}
		return
	}
	if bar := app.browser_ui().find_bar {
		if event.code == .escape && !event.cmd && !event.ctrl {
			app.close_browser_find_bar()
			ui.consume_key()
			return
		}
		if event.code in [.enter, .kp_enter] && ui.focused_id() == bar.input_id() {
			app.browser_find_bar_action(bar.action(if event.shift { 'previous' } else { 'next' }))
			ui.consume_key()
			return
		}
	}
	if app.handle_browser_popup_key(event.code.name()) {
		ui.consume_key()
		return
	}
	if _ := app.browser_ui().password_prompt {
		if event.code == .escape {
			app.dismiss_password_prompt()
			ui.consume_key()
			return
		}
	}
	app.note_address_key(event)
	if app.handle_address_suggestion_key(event) {
		ui.consume_key()
		return
	}
	if app.handle_devtools_key(event) {
		ui.consume_key()
		return
	}
	editing := app.address_active || ui.focused_id() == 'address'
	action := browserui.shortcut(event, editing, $if macos { true } $else { false })
	if action == '' { return }
	$if vox_ui2 ? {
		if ui.embedded_key_repeat() && action in ['bookmarks-toggle', 'bookmark-add', 'debug-toggle',
			'tab-new', 'tab-close', 'devtools-toggle', 'devtools-inspect', 'devtools-console'] {
			ui.consume_key()
			return
		}
	}
	ui.consume_key()
	match action {
		'address-focus' { app.focus_address_bar() }
		'address-cancel' { app.cancel_address_bar() }
		'debug-toggle' { app.toggle_browser_debug() }
		'settings-open' { show_browser_settings() }
		'find-open' { app.show_browser_find_bar() }
		'devtools-toggle' { app.toggle_devtools() }
		'devtools-inspect' { app.start_devtools_picker() }
		'devtools-console' { app.show_devtools_console() }
		'find-next', 'find-previous' { app.find_browser_step(action == 'find-next') }
		else {
			if action.starts_with('zoom-') {
				app.activate_browser_zoom(action)
			} else {
				app.activate_browser_chrome(action)
			}
		}
	}
	request_browser_frame()
}

fn browser_ui_scroll(_ f64, y f64, dx f64, dy f64) bool {
	if y < 0 || y >= tab_strip_height || address_bar_owner.app == unsafe { nil } { return false }
	mut app := address_bar_owner.app.active_browser_tab()
	if app.browser_ui().popup != none || app.browser_ui().tab_title_editor != none { return false }
	delta := if math.abs(dx) > math.abs(dy) { dx } else { dy }
	if math.abs(delta) > 0.5 {
		app.activate_tab_chrome(if delta > 0 { 'tab-previous' } else { 'tab-next' })
	}
	return true
}
