module main

// Pinned tabs are metadata of the tab owner: the shared session record for
// process tabs and the tab's own chrome state for in-process tabs.
fn (app &BrowserApp) browser_tab_pins() []bool {
	if app.process_tabs() { return app.tabs.session.state.tabs.map(it.pinned) }
	if app.tabs == unsafe { nil } { return [app.browser_ui().pinned] }
	return app.tabs.pages.map(it.browser_ui().pinned)
}

fn (mut app BrowserApp) set_browser_tab_pinned(target string, pinned bool) {
	index := app.browser_tab_index_for_identity(target)
	if index < 0 { return }
	if app.process_tabs() {
		app.tabs.session.set_pinned(target, pinned) or {
			app.status = 'Could not pin tab: ${err.msg()}'
			return
		}
	} else {
		mut tab := if app.tabs == unsafe { nil } { &app } else { app.tabs.pages[index] }
		mut state := tab.browser_ui()
		state.pinned = pinned
	}
	app.invalidate_tab_customization_snapshot()
	app.refresh_browser_ui()
}
