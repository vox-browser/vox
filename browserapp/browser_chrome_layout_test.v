module main

fn test_classic_chrome_geometry_matches_the_desktop_constants() {
	// Zero width means no window is laid out yet and keeps the classic chrome.
	assert !browser_chrome_layout(0).compact
	layout := browser_chrome_layout(1200)
	assert !layout.compact
	assert layout.button_left == 5
	assert layout.button_size == 22
	assert layout.button_top == tab_strip_height + 4
	assert layout.address_left == address_field_left
	assert layout.address_top == tab_strip_height + address_field_top
	assert layout.address_height == address_field_height
	assert layout.address_width == 1062
	assert layout.history_x == 1168
	assert layout.bar_height == toolbar_height
	assert layout.tab_height == tab_strip_height
	assert layout.show_address_info
}

fn test_compact_chrome_enlarges_targets_and_keeps_controls_separated() {
	for width in [390, 320] {
		layout := browser_chrome_layout(width)
		assert layout.compact
		assert layout.button_size >= 32
		assert layout.address_height >= 24
		assert !layout.show_address_info
		// Buttons tile from the left edge and never reach the address field.
		assert layout.button_left >= 0
		assert layout.tab_height == 36
		assert layout.address_left >= layout.button_left + 3 * layout.button_size
		// The address field stops before the history button, which stays on screen.
		assert layout.address_left + layout.address_width <= layout.history_x - 4
		assert layout.history_x + layout.button_size <= f64(width)
		assert layout.button_top + layout.button_size <= layout.tab_height + layout.bar_height
		assert layout.address_top + layout.address_height <= layout.tab_height + layout.bar_height
	}
}

fn test_compact_breakpoint_matches_the_v_ui_adaptive_width() {
	assert browser_chrome_layout(599).compact
	assert !browser_chrome_layout(600).compact
}

fn test_bookmark_bar_steps_aside_only_in_compact_windows() {
	assert bookmark_bar_shown(true, 1200)
	assert !bookmark_bar_shown(true, 390)
	assert !bookmark_bar_shown(false, 1200)
}

fn test_page_top_follows_the_window_width() {
	mut app := BrowserApp{}
	// Until a window is laid out, the classic desktop geometry applies.
	assert app.page_top() == f32(60)
	app.window_width = 390
	assert app.page_top() == f32(browser_chrome_layout(390).tab_height + browser_chrome_layout(390).bar_height)
	assert app.page_top() == f32(76)
	app.window_width = 1200
	assert app.page_top() == f32(60)
}
