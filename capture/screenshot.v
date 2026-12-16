module main

import os

fn (options &LaunchOptions) uses_hidden_screenshot_host(show_test_window bool) bool {
	return options.screenshot != '' && (options.headless_screenshot || !show_test_window)
}

fn (options &LaunchOptions) omits_capture_chrome(hidden_host bool, document_only bool) bool {
	return hidden_host && document_only && options.screenshot != '' && !options.auto_open_devtools
}

fn (app &BrowserApp) schedule_document_screenshot(path string) bool {
	$if macos {
		if path == '' { return false }
		if app.screenshot_interactive {
			C.schedule_native_interactive_document_screenshot(path, f64(app.page_top()), f64(app.viewport_width),
				f64(app.viewport_height), voidptr(app), native_document_capture_audit)
			return true
		}
		if os.getenv('VOX_CAPTURE_DOCUMENT_ONLY') == '1' {
			C.schedule_native_document_screenshot(path, f64(app.page_top()), f64(app.viewport_width),
				f64(app.viewport_height), voidptr(app), native_document_capture_audit)
			return true
		}
	}
	return false
}

fn (mut app App) schedule_native_screenshot(path string) {
	if app.closed { return }
	$if macos {
		C.schedule_native_screenshot(path)
	}
	$if linux || windows {
		app.capture_portable_screenshot(path)
	}
}
