module main

import browsersession
import browsersettings
import os
import platform

fn browser_session_profile_directory() string {
	return os.dir(browsersettings.default_path())
}

// browser_session_tracking excludes runs that must not change the user's
// saved session: child tab processes, detached-tab restores, and non-windowed
// engine, capture and layout runs.
fn browser_session_tracking(options LaunchOptions) bool {
	return !joins_process_tab_group() && options.restore_tab == '' && !options.headless_smoke
		&& !options.headless_layout_tree && options.screenshot == ''
}

fn startup_page_tabs(value string) []browsersession.Tab {
	mut tabs := []browsersession.Tab{}
	mut seen := map[string]bool{}
	for entry in value.split_any('\r\n,') {
		page := entry.trim_space()
		if page == '' || seen[page] { continue }
		seen[page] = true
		tabs << browsersession.Tab{ url: page }
	}
	return tabs
}

fn restorable_session_tabs(snapshot browsersession.Snapshot) []browsersession.Tab {
	mut tabs := []browsersession.Tab{cap: snapshot.tabs.len}
	for tab in snapshot.tabs {
		tabs << browsersession.Tab{
			url:   if tab.url in ['', 'about:blank'] { browser_new_tab_url } else { tab.url }
			title: tab.title
		}
	}
	return tabs
}

// startup_browser_session returns the tab set a window should open in order.
// A command-line document always wins, and crash recovery requires the marker
// that a clean exit removes.
fn startup_browser_session(options LaunchOptions) browsersession.Snapshot {
	if !browser_session_tracking(options) || options.source != '' {
		return browsersession.Snapshot{}
	}
	// The returned URLs outlive this scope until the first frame queues them.
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	settings := browsersettings.current()
	directory := browser_session_profile_directory()
	snapshot := match browsersettings.startup_mode_from_setting(settings.startup_mode) {
		.new_tab { browsersession.Snapshot{} }
		.continue_where_left_off {
			if browsersession.previous_run_crashed(directory) {
				browsersession.load_snapshot(browsersession.snapshot_path(directory)) or {
					browsersession.Snapshot{}
				}
			} else {
				browsersession.Snapshot{}
			}
		}
		.specific_pages { browsersession.Snapshot{ tabs: startup_page_tabs(settings.startup_pages) } }
	}
	return browsersession.Snapshot{ tabs: restorable_session_tabs(snapshot), active: snapshot.active }
}

// mark_browser_session_started runs after the previous marker was read: it
// records this run so an unclean exit can be recognized next time.
fn mark_browser_session_started() {
	directory := browser_session_profile_directory()
	browsersession.mark_running(directory) or { eprintln('Vox: cannot write the session marker: ${err}') }
}

// tab_restore_actions opens the remaining saved tabs and then selects the saved
// active one. Opens are emitted in reverse and in the background because both
// tab implementations insert a background tab next to its opener: replaying
// the list backwards lands the tabs in their saved order.
fn tab_restore_actions(tabs []browsersession.Tab, active int, total int) []string {
	mut actions := []string{cap: tabs.len + 1}
	for index := tabs.len - 1; index >= 0; index-- {
		actions << 'tab-open-background:${tabs[index].url}'
	}
	if total > 0 { actions << 'tab-select:${clamped_tab_index(active, total)}' }
	return actions
}

fn clamped_tab_index(index int, count int) int {
	if count <= 0 || index < 0 { return 0 }
	if index >= count { return count - 1 }
	return index
}

fn (mut app BrowserApp) queue_restored_browser_session() {
	if app.tabs == unsafe { nil } || app.restored_tabs.len == 0 { return }
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	total := app.restored_tabs.len + 1
	for action in tab_restore_actions(app.restored_tabs, app.restored_active, total) {
		app.tabs.pending_actions << action
	}
	app.restored_tabs = []browsersession.Tab{}
}

fn (app &BrowserApp) browser_session_snapshot() browsersession.Snapshot {
	if app.process_tabs() {
		session := app.tabs.session
		mut tabs := []browsersession.Tab{cap: session.state.tabs.len}
		for tab in session.state.tabs {
			tabs << browsersession.Tab{ url: tab.url, title: tab.title }
		}
		return browsersession.Snapshot{ tabs: tabs, active: session.selected_index() }
	}
	if app.tabs == unsafe { nil } { return browsersession.Snapshot{} }
	mut tabs := []browsersession.Tab{cap: app.tabs.pages.len}
	for tab in app.tabs.pages {
		tabs << browsersession.Tab{
			url:   if tab.address in ['', 'about:blank'] { browser_new_tab_url } else { tab.address }
			title: tab.browser_tab_title()
		}
	}
	return browsersession.Snapshot{ tabs: tabs, active: app.tabs.selected }
}

// persist_browser_session publishes the tab set whenever its identity changes.
// The tab-strip snapshot key already summarizes selection, URLs and titles for
// both process-backed and in-process tabs. Only the shown process writes, so a
// hidden tab cannot replace a newer tab set with its older view.
fn (mut app BrowserApp) persist_browser_session() {
	if app.tabs == unsafe { nil } { return }
	if app.process_tabs() && !app.tabs.session.visible() { return }
	key := app.browser_tab_snapshot_key()
	if key == app.tabs.persisted_key { return }
	snapshot := app.browser_session_snapshot()
	if snapshot.tabs.len == 0 { return }
	browsersession.save_snapshot(browsersession.snapshot_path(browser_session_profile_directory()), snapshot) or {
		eprintln('Vox: cannot save the browser session: ${err}')
		return
	}
	persistent := platform.enter_persistent()
	app.tabs.persisted_key = key.clone()
	platform.leave_persistent(persistent)
}

// finish_browser_session publishes the final tab set and, when this process
// ends the run, removes the crash marker. The snapshot stays for the next
// startup mode that wants it.
fn (mut app BrowserApp) finish_browser_session(clear_marker bool) {
	if app.tabs != unsafe { nil } {
		snapshot := app.browser_session_snapshot()
		if snapshot.tabs.len > 0 {
			browsersession.save_snapshot(browsersession.snapshot_path(browser_session_profile_directory()), snapshot) or {
				eprintln('Vox: cannot save the browser session: ${err}')
			}
		}
	}
	if clear_marker {
		browsersession.clear_running(browser_session_profile_directory())
	}
}
