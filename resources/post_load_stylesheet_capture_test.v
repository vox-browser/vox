module main

// A matched-endpoint capture does not wait for a stylesheet that a script
// requested after the load event, but still waits for earlier resources.
fn test_post_load_stylesheet_requests_do_not_block_capture() {
	mut app := BrowserApp{
		background_resource_pending: {
			'https://capture.test/early.css':  true
			'https://capture.test/player.css': true
		}
		post_load_stylesheet_requests: {
			'https://capture.test/player.css': true
		}
	}
	assert app.has_capture_blocking_background_resources()
	app.background_resource_pending.delete('https://capture.test/early.css')
	assert !app.has_capture_blocking_background_resources()
	app.post_load_stylesheet_requests.clear()
	assert app.has_capture_blocking_background_resources()
	app.background_resource_pending.clear()
	assert !app.has_capture_blocking_background_resources()
}
