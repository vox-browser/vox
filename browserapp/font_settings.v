module main

// Apply a changed minimum font size to one tab's committed document.
fn (mut app BrowserApp) refresh_browser_minimum_font_size(minimum f64) {
	if app.document == unsafe { nil } { return }
	if app.document.minimum_font_size() == minimum { return }
	app.document.set_minimum_font_size(minimum)
	request_browser_frame()
}

// Settings are shared by tabs, so a saved floor reaches every open document.
fn apply_browser_minimum_font_size_to_open_tabs(minimum f64) {
	if address_bar_owner.app == unsafe { nil } { return }
	mut app := address_bar_owner.app.active_browser_tab()
	if app.tabs == unsafe { nil } {
		app.refresh_browser_minimum_font_size(minimum)
		return
	}
	for tab in app.tabs.pages {
		mut owner := unsafe { &BrowserApp(tab) }
		owner.refresh_browser_minimum_font_size(minimum)
	}
}
