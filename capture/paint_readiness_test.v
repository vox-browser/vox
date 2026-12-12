module main

import dom
import gg
import os

fn test_only_hidden_document_screenshots_omit_browser_chrome() {
	interactive := LaunchOptions{}
	assert !interactive.uses_hidden_screenshot_host(false)
	assert !interactive.omits_capture_chrome(false, true)
	mut capture := LaunchOptions{ screenshot: 'document.png' }
	assert capture.uses_hidden_screenshot_host(false)
	assert !capture.uses_hidden_screenshot_host(true)
	assert capture.omits_capture_chrome(true, true)
	assert !capture.omits_capture_chrome(true, false)
	assert !capture.omits_capture_chrome(false, true)
	capture.headless_screenshot = true
	assert capture.uses_hidden_screenshot_host(true)
	capture.auto_open_devtools = true
	assert !capture.omits_capture_chrome(true, true)
}

fn test_native_capture_waits_for_document_readiness_and_keeps_progressive_windows() {
	$if !macos { return }
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.update_readiness(.loading)
	mut app := &BrowserApp{document: document, ctx: &gg.Context{native_rendering: true}, screenshot_path: 'capture.png'}
	assert !app.document_pixels_ready_for_frame()
	app.screenshot_path = ''
	assert app.document_pixels_ready_for_frame()
	app.screenshot_path = 'capture.png'
	app.ctx = &gg.Context{native_rendering: false}
	assert app.document_pixels_ready_for_frame()
	app.ctx = &gg.Context{native_rendering: true}
	app.screenshot_scheduled = true
	assert app.document_pixels_ready_for_frame()
	app.screenshot_scheduled = false
	document.update_readiness(.complete)
	assert app.document_resources_ready_for_capture()
	assert app.document_pixels_ready_for_frame()
}

fn test_document_capture_keeps_the_ico_fallback_off_the_critical_path() {
	$if !macos { return }
	previous := os.getenv_opt('VOX_CAPTURE_DOCUMENT_ONLY')
	defer {
		if value := previous { os.setenv('VOX_CAPTURE_DOCUMENT_ONLY', value, true) }
		else { os.unsetenv('VOX_CAPTURE_DOCUMENT_ONLY') }
	}
	mut document := dom.Document.create(dom.url_about_blank())
	defer { document.finalize() }
	document.update_readiness(.complete)
	mut app := BrowserApp{
		document: document
		ctx: &gg.Context{native_rendering: true}
		screenshot_path: 'capture.png'
	}
	address := 'https://capture.test/favicon.ico'
	mut jobs := []ResourceFetchJob{}
	app.enqueue_background_resource(address, mut jobs, tab_favicon: true)
	assert jobs.len == 1

	os.unsetenv('VOX_CAPTURE_DOCUMENT_ONLY')
	assert !app.document_pixels_ready_for_frame()
	os.setenv('VOX_CAPTURE_DOCUMENT_ONLY', '1', true)
	assert app.document_pixels_ready_for_frame()

	app.enqueue_background_resource(address, mut jobs)
	assert jobs.len == 1
	assert !app.document_pixels_ready_for_frame()
}

fn test_capture_javascript_startup_preserves_interactive_and_explicit_settings() {
	previous := os.getenv_opt('JSC_numberOfGCMarkers')
	defer {
		if value := previous { os.setenv('JSC_numberOfGCMarkers', value, true) }
		else { os.unsetenv('JSC_numberOfGCMarkers') }
	}
	os.unsetenv('JSC_numberOfGCMarkers')
	assert !configure_capture_javascript_startup(false, false)
	assert !configure_capture_javascript_startup(true, true)
	assert os.getenv_opt('JSC_numberOfGCMarkers') == none
	assert configure_capture_javascript_startup(true, false)
	assert os.getenv('JSC_numberOfGCMarkers') == '1'
	os.setenv('JSC_numberOfGCMarkers', '4', true)
	assert configure_capture_javascript_startup(true, false)
	assert os.getenv('JSC_numberOfGCMarkers') == '4'
}
