module main

// duplicate_browser_tab opens a tab at the source tab's address. Process tabs
// insert the copy after their source through the session's opener record; an
// in-process copy reuses the tab-open path after selecting the source.
fn (mut app BrowserApp) duplicate_browser_tab(index int) {
	if index < 0 || index >= app.browser_tab_count() { return }
	if app.process_tabs() {
		tab := app.tabs.session.state.tabs[index]
		address := if tab.url == '' { browser_new_tab_url } else { tab.url }
		app.open_process_tab_after(address, false, tab.id)
		return
	}
	if app.tabs == unsafe { nil } {
		address := if app.address == '' { browser_new_tab_url } else { app.address }
		app.activate_tab_chrome('tab-open:${address}')
		return
	}
	if app.tabs.selected != index { app.select_browser_tab(index) }
	address := if app.tabs.pages[index].address == '' {
		browser_new_tab_url
	} else {
		app.tabs.pages[index].address
	}
	app.activate_tab_chrome('tab-open:${address}')
}
