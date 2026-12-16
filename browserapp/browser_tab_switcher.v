module main

import browserui
import platform
import time
import ui

fn (app &BrowserApp) browser_tab_switcher_entries() []browserui.TabSwitcherEntry {
	titles := app.cached_browser_tab_titles(true)
	pins := app.browser_tab_pins()
	selected := app.browser_selected_tab()
	count := app.browser_tab_count()
	mut entries := []browserui.TabSwitcherEntry{cap: count}
	for index in 0 .. count {
		entries << browserui.TabSwitcherEntry{
			index: index
			title: if index < titles.len { titles[index].clone() } else { '' }
			url: app.browser_tab_url(index)
			pinned: index < pins.len && pins[index]
			selected: index == selected
		}
	}
	return entries
}

fn (app &BrowserApp) browser_tab_url(index int) string {
	if app.process_tabs() {
		if index < 0 || index >= app.tabs.session.state.tabs.len { return '' }
		return app.tabs.session.state.tabs[index].url
	}
	if app.tabs == unsafe { nil } { return if index == 0 { app.address } else { '' } }
	if index < 0 || index >= app.tabs.pages.len { return '' }
	return app.tabs.pages[index].address
}

fn (mut app BrowserApp) show_browser_tab_switcher() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if app.browser_ui().find_bar != none { app.close_browser_find_bar() }
	app.dismiss_browser_popup()
	app.blur_address_bar()
	mut state := app.browser_ui()
	state.tab_switcher = browserui.new_tab_switcher(u64(time.sys_mono_now()), app.browser_tab_switcher_entries())
	state.tab_switcher_focus_pending = true
	state.version++
	app.refresh_browser_ui()
	app.focus_browser_tab_switcher()
}

// The custom renderer mounts on its next draw; the native backend mounts now.
fn (app &BrowserApp) focus_browser_tab_switcher() {
	mut state := app.browser_ui()
	if !state.tab_switcher_focus_pending { return }
	switcher := state.tab_switcher or { return }
	ui.focus(switcher.input_id())
	if ui.focused_id() == switcher.input_id() { state.tab_switcher_focus_pending = false }
}

fn (mut app BrowserApp) close_browser_tab_switcher() {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	if app.browser_ui().tab_switcher == none { return }
	app.dismiss_browser_popup()
	ui.blur_embedded_textbox()
	app.refresh_browser_ui()
	request_browser_frame()
}

fn (mut app BrowserApp) handle_browser_tab_switcher_key(key string) bool {
	mut state := app.browser_ui()
	mut switcher := state.tab_switcher or { return false }
	if key in ['up', 'down', 'home', 'end'] {
		switcher.key_action(key)
		state.tab_switcher = switcher
		state.version++
		app.refresh_browser_ui()
		return true
	}
	action := switcher.key_action(key)
	if action != '' {
		app.browser_tab_switcher_action(action)
		return true
	}
	return false
}

fn (mut app BrowserApp) browser_tab_switcher_action(action string) {
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	mut state := app.browser_ui()
	mut switcher := state.tab_switcher or { return }
	parts := action.split(':')
	if parts.len != 3 || parts[0] != 'tab-switcher' || parts[1].u64() != switcher.token { return }
	name := parts[2]
	if name == 'close' {
		app.close_browser_tab_switcher()
		return
	}
	if name == 'change' {
		switcher.query = ui.text(switcher.input_id()).clone()
		switcher.active = 0
		switcher.apply_query()
		state.tab_switcher = switcher
		state.version++
		app.refresh_browser_ui()
		return
	}
	mut index := -1
	if name == 'select' {
		if switcher.matches.len == 0 { return }
		index = switcher.entries[switcher.matches[switcher.active]].index
	} else if name.starts_with('select-') {
		index = name.all_after('select-').int()
	} else {
		return
	}
	app.close_browser_tab_switcher()
	app.activate_tab_chrome('tab-select:${index}')
}
