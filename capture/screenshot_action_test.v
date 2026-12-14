module main

fn test_browser_screenshot_file_name_is_a_png_named_after_its_timestamp() {
	assert browser_screenshot_file_name(1700000000) == 'vox-screenshot-1700000000.png'
	assert browser_screenshot_default_path(1700000000).ends_with('vox-screenshot-1700000000.png')
}

fn test_interactive_screenshot_deadline_expires_once() {
	assert !interactive_screenshot_expired(0, 100)
	assert !interactive_screenshot_expired(101, 100)
	assert interactive_screenshot_expired(100, 100)
	assert interactive_screenshot_expired(100, 101)
}

fn test_request_browser_screenshot_enters_capture_mode_and_rejects_a_second_request() {
	mut app := BrowserApp{}
	assert app.request_browser_screenshot('first.png', false, 1000)
	assert app.screenshot_path == 'first.png'
	assert app.screenshot_interactive
	assert !app.screenshot_copy_to_clipboard
	assert app.screenshot_deadline_ns == 1000 + interactive_screenshot_timeout_ns
	assert !app.screenshot_scheduled
	assert !app.request_browser_screenshot('second.png', true, 2000)
	assert app.screenshot_path == 'first.png'
	assert !app.screenshot_copy_to_clipboard
}

fn test_completing_a_browser_screenshot_clears_capture_mode_and_reports_the_path() {
	mut app := BrowserApp{}
	app.request_browser_screenshot('saved.png', false, 1000)
	app.complete_browser_screenshot(true, '')
	assert app.screenshot_path == ''
	assert !app.screenshot_interactive
	assert app.screenshot_deadline_ns == 0
	assert app.status == 'Screenshot saved: saved.png'
	// A late native callback must not overwrite the restored state.
	app.complete_browser_screenshot(true, '')
	assert app.status == 'Screenshot saved: saved.png'
}

fn test_failed_browser_screenshot_reports_its_reason() {
	mut app := BrowserApp{}
	app.request_browser_screenshot('failed.png', false, 1000)
	app.complete_browser_screenshot(false, 'invalid bounds')
	assert app.status == 'Screenshot failed: invalid bounds'
	assert app.screenshot_path == ''
	assert !app.screenshot_interactive
}
